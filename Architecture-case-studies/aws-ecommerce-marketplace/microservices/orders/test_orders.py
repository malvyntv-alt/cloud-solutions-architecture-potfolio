import json
import os
import time
from concurrent.futures import ThreadPoolExecutor
from types import SimpleNamespace
from uuid import uuid4

import jwt
import psycopg
import pytest
from botocore.stub import Stubber
from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi.testclient import TestClient

import auth
import delivery
import main

# Tests drive outbox polling explicitly instead of starting the lifespan thread.
api = TestClient(main.app)
key = rsa.generate_private_key(public_exponent=65537, key_size=2048)


@pytest.fixture(autouse=True)
def db(monkeypatch):
    assert main.aws("dynamodb").meta.endpoint_url == "http://dynamo:8000"
    signer = SimpleNamespace(key=key.public_key())
    monkeypatch.setattr(auth, "keys", lambda issuer: SimpleNamespace(
        get_signing_key_from_jwt=lambda token: signer))
    with psycopg.connect(os.environ["TEST_ADMIN_URL"], autocommit=True) as admin:
        admin.execute("TRUNCATE orders.outbox, orders.purchases, catalog.products")
        yield admin


def headers(owner, request=None):
    claims = dict(iss=os.environ["COGNITO_ISSUER"], sub=str(owner), token_use="access",
                  client_id=os.environ["COGNITO_CLIENT_ID"], iat=int(time.time()),
                  exp=int(time.time()) + 300)
    return {"Authorization": "Bearer " + jwt.encode(claims, key, algorithm="RS256"),
            "Idempotency-Key": str(request or uuid4())}


def product(db, stock=3):
    pid = uuid4()
    db.execute("""INSERT INTO catalog.products
        (id,seller_id,sku,name,description,price_cents,stock)
        VALUES (%s,%s,'SKU','Mug','',500,%s)""", (pid, uuid4(), stock))
    return pid


def cart(owner, items, version=1):
    main.aws("dynamodb").put_item(TableName=main.TABLE, Item={
        "customer": {"S": str(owner)}, "version": {"N": str(version)},
        "items": {"M": {str(k): {"N": str(v)} for k, v in items.items()}}
    })


def submit(h, total=500, version=1):
    return api.post("/orders", headers=h, json={
        "cart_version": version, "expected_total_cents": total
    })


def test_checkout_and_auth(db):
    assert api.get("/health").status_code == 200
    assert submit({}).status_code in (401, 403)
    buyer = uuid4()
    h = headers(buyer)
    cart(buyer, {product(db): 2})
    created = submit(h, 1000)
    assert created.status_code == 201, created.text
    order = created.json()
    assert order["status"] == "pending_payment"
    assert order["lines"][0]["unit_cents"] == 500
    assert submit(h, 1000).json() == order
    assert submit(h, 900).status_code == 409
    assert submit(headers(buyer), 1000).status_code == 409
    assert api.get("/orders", headers=h).json() == [order]
    url = "/orders/" + order["id"]
    assert api.get(url, headers=h).json() == order
    assert api.get(url, headers=headers(uuid4())).status_code == 404
    assert db.execute("SELECT stock,version FROM catalog.products").fetchone() == (1, 2)


def test_rollback(db):
    buyer = uuid4()
    h = headers(buyer)
    a, b = sorted([product(db), product(db)])
    cart(buyer, {a: 1, b: 4})
    assert submit(h, 2500).status_code == 409
    cart(buyer, {a: 1}, 2)
    assert submit(h).status_code == 409
    assert submit(h, 501, 2).status_code == 409
    db.execute("UPDATE catalog.products SET active=false")
    assert submit(h, 500, 2).status_code == 409
    assert db.execute("SELECT sum(stock) FROM catalog.products").fetchone()[0] == 6
    assert db.execute("SELECT count(*) FROM orders.outbox").fetchone()[0] == 0
    assert api.get("/orders", headers=h).json() == []


def test_duplicate_requests(db):
    buyer = uuid4()
    h = headers(buyer)
    cart(buyer, {product(db): 1})
    with ThreadPoolExecutor(2) as pool:
        results = list(pool.map(submit, [h, h]))
    assert sorted(r.status_code for r in results) == [200, 201]
    assert results[0].json() == results[1].json()
    assert db.execute("SELECT stock FROM catalog.products").fetchone()[0] == 2


def test_last_unit(db):
    buyers = [uuid4(), uuid4()]
    pid = product(db, 1)
    for buyer in buyers:
        cart(buyer, {pid: 1})
    with ThreadPoolExecutor(2) as pool:
        results = list(pool.map(submit, [headers(b) for b in buyers]))
    assert sorted(r.status_code for r in results) == [201, 409]
    assert db.execute("SELECT stock FROM catalog.products").fetchone()[0] == 0


def test_delivery_retry(db):
    buyer = uuid4()
    cart(buyer, {product(db): 1})
    order = submit(headers(buyer)).json()
    entry = {"Source": "marketplace.orders", "DetailType": "OrderCreated",
             "EventBusName": "local-orders", "Detail": json.dumps({
                 "order_id": order["id"], "total_cents": 500,
                 "currency": "USD", "status": "pending_payment"})}
    with Stubber(main.aws("events")) as stub:
        stub.add_response("put_events", {"FailedEntryCount": 1, "Entries": [
            {"ErrorCode": "InternalFailure"}]}, {"Entries": [entry]})
        stub.add_response("put_events", {"FailedEntryCount": 0, "Entries": [
            {"EventId": str(uuid4())}]}, {"Entries": [entry]})
        assert delivery.deliver_one()
        assert main.read_cart(buyer)["items"]["M"] == {}
        assert main.read_cart(buyer)["version"]["N"] == "2"
        assert delivery.deliver_one()
        assert db.execute("SELECT attempts FROM orders.outbox").fetchall() == [(1,)]
        db.execute("UPDATE orders.outbox SET due=now()")
        assert delivery.deliver_one()
        assert not delivery.deliver_one()
        stub.assert_no_pending_responses()


def test_newer_cart_survives(db):
    buyer = uuid4()
    pid = product(db)
    cart(buyer, {pid: 1})
    assert submit(headers(buyer)).status_code == 201
    cart(buyer, {pid: 2}, 2)
    assert delivery.deliver_one()
    assert main.read_cart(buyer)["items"]["M"][str(pid)] == {"N": "2"}
