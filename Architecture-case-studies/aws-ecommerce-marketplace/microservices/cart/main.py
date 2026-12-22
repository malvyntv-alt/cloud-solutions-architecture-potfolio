import os
from functools import lru_cache
from uuid import UUID

import boto3
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError
from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field

from auth import identity

app = FastAPI(title="Marketplace cart", version="1.0.0")
TABLE = os.environ["CART_TABLE"]
MAX_ITEMS = 100


class Quantity(BaseModel):
    model_config = ConfigDict(extra="forbid")
    quantity: int = Field(strict=True, ge=1, le=99)


class Cart(BaseModel):
    version: int
    items: dict[UUID, int]


@lru_cache
def client():
    return boto3.client(
        "dynamodb", region_name=os.getenv("AWS_REGION") or os.getenv("AWS_DEFAULT_REGION"),
        config=Config(connect_timeout=2, read_timeout=3, retries={"total_max_attempts": 2}),
    )


@app.exception_handler(BotoCoreError)
@app.exception_handler(ClientError)
async def unavailable(request, exc):
    return JSONResponse(status_code=503, content={"detail": "Cart storage unavailable"})


def customer(claims=Depends(identity)) -> str:
    return str(UUID(claims["sub"]))


def read(owner: str) -> Cart:
    result = client().get_item(
        TableName=TABLE, Key={"customer": {"S": owner}}, ConsistentRead=True
    )
    if "Item" not in result:
        return Cart(version=0, items={})
    row = result["Item"]
    return Cart(version=int(row["version"]["N"]),
                items={UUID(k): int(v["N"]) for k, v in row["items"]["M"].items()})


def conflict():
    return HTTPException(409, "Cart changed. Reload the cart before retrying.")


def save(owner: str, cart: Cart) -> Cart:
    # Preserve an empty cart's version so stale requests cannot recreate cleared items.
    guard = {"ConditionExpression": "attribute_not_exists(customer)"}
    if cart.version:
        guard = {
            "ConditionExpression": "#v = :old",
            "ExpressionAttributeNames": {"#v": "version"},
            "ExpressionAttributeValues": {":old": {"N": str(cart.version)}},
        }
    try:
        client().put_item(
            TableName=TABLE,
            Item={
                "customer": {"S": owner},
                "version": {"N": str(cart.version + 1)},
                "items": {"M": {str(k): {"N": str(v)} for k, v in cart.items.items()}},
            },
            **guard,
        )
    except ClientError as exc:
        if exc.response["Error"]["Code"] == "ConditionalCheckFailedException":
            raise conflict() from None
        raise
    return Cart(version=cart.version + 1, items=cart.items)


def current(version: int = Query(ge=0), owner: str = Depends(customer)) -> Cart:
    cart = read(owner)
    if version != cart.version:
        raise conflict()
    return cart


@app.get("/health")
def health():
    read("__readiness__")
    return {"status": "ready"}


@app.get("/cart")
def get_cart(owner: str = Depends(customer)) -> Cart:
    return read(owner)


@app.put("/cart/items/{product_id}")
def set_quantity(product_id: UUID, body: Quantity, owner: str = Depends(customer),
                 cart: Cart = Depends(current)) -> Cart:
    if product_id not in cart.items and len(cart.items) >= MAX_ITEMS:
        raise HTTPException(409, "Cart is limited to 100 different products")
    cart.items[product_id] = body.quantity
    return save(owner, cart)


@app.delete("/cart/items/{product_id}")
def remove(product_id: UUID, owner: str = Depends(customer),
           cart: Cart = Depends(current)) -> Cart:
    if product_id not in cart.items:
        raise HTTPException(404, "Product is not in this cart")
    del cart.items[product_id]
    return save(owner, cart)


@app.delete("/cart")
def clear(owner: str = Depends(customer), cart: Cart = Depends(current)) -> Cart:
    cart.items.clear()
    return save(owner, cart)
