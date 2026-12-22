import os
import time
from concurrent.futures import ThreadPoolExecutor
from types import SimpleNamespace
from uuid import uuid4

import jwt
import pytest
from botocore.exceptions import EndpointConnectionError
from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi.testclient import TestClient

import auth
import main

api = TestClient(main.app)
key = rsa.generate_private_key(public_exponent=65537, key_size=2048)


@pytest.fixture(autouse=True)
def local_keys(monkeypatch):
    assert main.client().meta.endpoint_url == "http://dynamo:8000"
    signer = SimpleNamespace(key=key.public_key())
    monkeypatch.setattr(auth, "keys", lambda issuer: SimpleNamespace(
        get_signing_key_from_jwt=lambda token: signer))


def token(**changes):
    claims = dict(iss=os.environ["COGNITO_ISSUER"], sub=str(uuid4()), token_use="access",
                  client_id=os.environ["COGNITO_CLIENT_ID"], iat=int(time.time()),
                  exp=int(time.time()) + 300)
    raw = jwt.encode({**claims, **changes}, key, algorithm="RS256")
    return {"Authorization": "Bearer " + raw}


def test_health(monkeypatch):
    assert api.get("/health").json() == {"status": "ready"}
    def offline(**kwargs):
        raise EndpointConnectionError(endpoint_url="http://dynamo:8000")
    monkeypatch.setattr(main.client(), "get_item", offline)
    assert api.get("/health").status_code == 503


def test_auth():
    assert api.get("/cart").status_code in (401, 403)
    for bad in [token(exp=1), token(token_use="id"), token(client_id="wrong"),
                token(iss="https://other.invalid")]:
        assert api.get("/cart", headers=bad).status_code == 401


def test_lifecycle_and_isolation():
    a, b = token(), token()
    product = str(uuid4())
    url = "/cart/items/" + product
    empty = {"items": {}, "version": 0}
    assert api.get("/cart", headers=a).json() == empty
    added = api.put(url + "?version=0", headers=a, json={"quantity": 3})
    assert added.json() == {"items": {product: 3}, "version": 1}
    assert api.get("/cart", headers=b).json() == empty
    assert api.delete(url + "?version=0", headers=b).status_code == 404
    changed = api.put(url + "?version=1", headers=a, json={"quantity": 7})
    assert changed.json() == {"items": {product: 7}, "version": 2}
    assert api.delete(url + "?version=1", headers=a).status_code == 409
    assert api.delete(url + "?version=2", headers=a).json() == {"items": {}, "version": 3}
    assert api.put(url + "?version=3", headers=a, json={"quantity": 1}).status_code == 200
    assert api.delete("/cart?version=4", headers=a).json() == {"items": {}, "version": 5}
    assert api.put(url + "?version=0", headers=a, json={"quantity": 3}).status_code == 409


def test_validation():
    h = token()
    url = f"/cart/items/{uuid4()}?version=0"
    for body in [{"quantity": n} for n in (0, -1, 100, 1.2, True, "2")] + [
        {"quantity": 1, "customer": str(uuid4())}, {"quantity": 1, "price": 1}
    ]:
        assert api.put(url, headers=h, json=body).status_code == 422
    assert api.delete("/cart", headers=h).status_code == 422


def test_concurrent_writes():
    h = token()
    def write(version):
        return api.put(f"/cart/items/{uuid4()}?version={version}",
                       headers=h, json={"quantity": 1}).status_code
    with ThreadPoolExecutor(2) as pool:
        for version in [0, 1]:
            assert sorted(pool.map(write, [version, version])) == [200, 409]
    assert len(api.get("/cart", headers=h).json()["items"]) == 2


def test_capacity(monkeypatch):
    monkeypatch.setattr(main, "MAX_ITEMS", 1)
    h = token()
    first = f"/cart/items/{uuid4()}"
    other = f"/cart/items/{uuid4()}"
    assert api.put(first + "?version=0", headers=h, json={"quantity": 1}).status_code == 200
    assert api.put(other + "?version=1", headers=h, json={"quantity": 1}).status_code == 409
    assert api.put(first + "?version=1", headers=h, json={"quantity": 99}).status_code == 200
