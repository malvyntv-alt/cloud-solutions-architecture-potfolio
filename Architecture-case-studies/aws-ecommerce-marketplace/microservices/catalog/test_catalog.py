import os
import time
from concurrent.futures import ThreadPoolExecutor
from types import SimpleNamespace
from uuid import uuid4

import jwt
import pytest
from cryptography.hazmat.primitives.asymmetric import rsa
from fastapi.testclient import TestClient

import auth
from main import app

client = TestClient(app)
private = rsa.generate_private_key(public_exponent=65537, key_size=2048)
owner = str(uuid4())


@pytest.fixture(autouse=True)
def test_keys(monkeypatch):
    signer = SimpleNamespace(key=private.public_key())
    monkeypatch.setattr(auth, "keys", lambda issuer: SimpleNamespace(
        get_signing_key_from_jwt=lambda token: signer))


def headers(**changes):
    claims = {"iss": os.environ["COGNITO_ISSUER"], "sub": owner,
              "client_id": os.environ["COGNITO_CLIENT_ID"], "token_use": "access",
              "exp": int(time.time()) + 300, "iat": int(time.time()),
              "cognito:groups": ["sellers"]}
    token = jwt.encode({**claims, **changes}, private, algorithm="RS256")
    return {"Authorization": "Bearer " + token}


def item():
    return dict(sku=uuid4().hex, name="Wooden bowl", price_cents=1250, stock=3)


def test_readiness():
    assert client.get("/health").json() == {"status": "ready"}


def test_permissions():
    assert client.get("/catalog").status_code in (401, 403)
    for changes in [{"token_use": "id"}, {"client_id": "wrong"}, {"exp": 1},
                    {"iss": "https://wrong.invalid"}]:
        assert client.get("/catalog", headers=headers(**changes)).status_code == 401
    shopper = headers(**{"cognito:groups": []})
    assert client.get("/catalog", headers=shopper).status_code == 200
    assert client.post("/catalog", json=item(), headers=shopper).status_code == 403


def test_input():
    for invalid in [dict(stock=-1), dict(price_cents=0), dict(price_cents=1.1),
                    dict(name=" "), dict(seller_id=str(uuid4()))]:
        assert client.post("/catalog", headers=headers(), json={**item(), **invalid}).status_code == 422


def test_lifecycle():
    data = item()
    h = headers()
    response = client.post("/catalog", json=data, headers=h)
    assert response.status_code == 201, response.text
    product = response.json()
    assert product["seller_id"] == owner
    path = "/catalog/" + product["id"]
    assert client.get(path, headers=h).json() == product
    assert client.post("/catalog", json=data, headers=h).status_code == 409
    other = headers(sub=str(uuid4()))
    assert client.post("/catalog", json=data, headers=other).status_code == 201
    assert client.delete(path + "?version=1", headers=other).status_code == 404
    page = client.get("/catalog?q=BOWL&limit=1", headers=h).json()
    second = client.get("/catalog?q=bowl&after=" + page[0]["id"], headers=h).json()
    assert second and page[0] not in second
    del data["sku"]
    update = dict(data, version=1, stock=2)
    assert client.put(path, json=update, headers=other).status_code == 404
    with ThreadPoolExecutor(2) as pool:
        statuses = list(pool.map(lambda _: client.put(path, json=update, headers=h).status_code, range(2)))
    assert sorted(statuses) == [200, 409]
    assert client.get(path, headers=h).json()["stock"] == 2
    assert client.delete(path + "?version=1", headers=h).status_code == 409
    assert client.delete(path + "?version=2", headers=h).status_code == 204
    assert client.get(path, headers=h).status_code == 404
    assert product["id"] not in [p["id"] for p in client.get("/catalog", headers=h).json()]

def test_invalid_signature():
    token = jwt.encode({"sub": owner}, "untrusted" * 5, algorithm="HS256")
    assert client.get("/catalog", headers={"Authorization": "Bearer " + token}).status_code == 401


def test_proxy_uses_iam_and_verified_tls(monkeypatch):
    from unittest.mock import Mock
    import db
    monkeypatch.setenv("DB_HOST", "proxy.example.org")
    rds = Mock()
    rds.generate_db_auth_token.return_value = "temporary-token"
    monkeypatch.setattr(db.boto3, "client", lambda service: rds)
    monkeypatch.setattr(db.psycopg, "connect", lambda **kwargs: kwargs)
    config = db.connect()
    rds.generate_db_auth_token.assert_called_once_with(
        DBHostname="proxy.example.org", Port=5432, DBUsername="catalog"
    )
    assert config["sslmode"] == "verify-full"
    assert config["password"] == "temporary-token"
    assert config["user"] == "catalog"
