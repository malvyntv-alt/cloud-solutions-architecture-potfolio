from contextlib import asynccontextmanager
from threading import Event, Thread
from uuid import UUID, uuid4

import psycopg
from botocore.exceptions import BotoCoreError, ClientError
from fastapi import Depends, FastAPI, Header, HTTPException, Query, Response
from fastapi.responses import JSONResponse
from psycopg.types.json import Jsonb
from pydantic import BaseModel, ConfigDict, Field

from auth import identity
from db import connect
from delivery import TABLE, aws, drain


@asynccontextmanager
async def lifespan(app):
    stop = Event()
    worker = Thread(target=drain, args=(stop,), daemon=True)
    worker.start()
    try:
        yield
    finally:
        stop.set()
        worker.join(timeout=5)


app = FastAPI(title="Marketplace orders", version="1.0.0", lifespan=lifespan)
COLUMNS = "id, cart_version, lines, total_cents, status, created_at"


class Checkout(BaseModel):
    model_config = ConfigDict(extra="forbid")
    cart_version: int = Field(strict=True, gt=0, le=2**63 - 1)
    expected_total_cents: int = Field(strict=True, gt=0, le=2**63 - 1)


@app.exception_handler(psycopg.Error)
@app.exception_handler(BotoCoreError)
@app.exception_handler(ClientError)
async def unavailable(request, exc):
    return JSONResponse(status_code=503, content={"detail": "Order storage unavailable"})


def customer(claims=Depends(identity)):
    return UUID(claims["sub"])


def read_cart(owner):
    return aws("dynamodb").get_item(
        TableName=TABLE, Key={"customer": {"S": str(owner)}}, ConsistentRead=True
    ).get("Item")


@app.get("/health")
def health():
    with connect() as db:
        db.execute("SELECT id FROM orders.purchases LIMIT 0")
        db.execute("SELECT order_id FROM orders.outbox LIMIT 0")
    read_cart("__readiness__")
    return {"status": "ready"}


@app.post("/orders", status_code=201)
def checkout(body: Checkout, response: Response, idempotency_key: UUID = Header(),
             owner: UUID = Depends(customer)):
    with connect() as db:
        # Serialize repeated submissions by the same buyer, even across ECS tasks.
        db.execute("SELECT pg_advisory_xact_lock(hashtextextended(%s, 0))", (str(owner),))
        prior = db.execute(
            f"SELECT {COLUMNS}, request_id FROM orders.purchases WHERE customer=%s "
            "AND (request_id=%s OR cart_version=%s)",
            (owner, idempotency_key, body.cart_version),
        ).fetchone()
        if prior:
            if (prior.pop("request_id") != idempotency_key or
                    prior["cart_version"] != body.cart_version or
                    prior["total_cents"] != body.expected_total_cents):
                raise HTTPException(409, "Request key or cart version already used")
            response.status_code = 200
            return prior

        cart = read_cart(owner)
        if not cart or int(cart["version"]["N"]) != body.cart_version:
            raise HTTPException(409, "Reload the cart before checkout")
        items = cart["items"]["M"]
        if not 1 <= len(items) <= 100:
            raise HTTPException(409, "Invalid cart size")
        lines = []
        total = 0
        # Stable lock order avoids cycles when customers buy overlapping baskets.
        for product, value in sorted(items.items()):
            qty = int(value["N"])
            row = db.execute("SELECT * FROM orders.take_stock(%s,%s)",
                             (UUID(product), qty)).fetchone()
            if not row:
                raise HTTPException(409, "Product unavailable or insufficient stock")
            total += qty * row["price_cents"]
            lines.append({"product_id": product, "quantity": qty, "name": row["name"],
                          "seller_id": str(row["seller_id"]), "unit_cents": row["price_cents"]})
        if total != body.expected_total_cents:
            raise HTTPException(409, "Review current prices before checkout")
        order_id = uuid4()
        order = db.execute(
            "INSERT INTO orders.purchases (id,customer,request_id,cart_version,lines,total_cents) "
            f"VALUES (%s,%s,%s,%s,%s,%s) RETURNING {COLUMNS}",
            (order_id, owner, idempotency_key, body.cart_version, Jsonb(lines), total),
        ).fetchone()
        db.execute("INSERT INTO orders.outbox(order_id,kind) VALUES (%s,'publish'),(%s,'clear')",
                   (order_id, order_id))
        return order


@app.get("/orders")
def history(owner: UUID = Depends(customer), limit: int = Query(20, ge=1, le=100)):
    with connect() as db:
        return db.execute(f"SELECT {COLUMNS} FROM orders.purchases WHERE customer=%s "
                          "ORDER BY created_at DESC LIMIT %s", (owner, limit)).fetchall()


@app.get("/orders/{order_id}")
def detail(order_id: UUID, owner: UUID = Depends(customer)):
    with connect() as db:
        row = db.execute(f"SELECT {COLUMNS} FROM orders.purchases WHERE id=%s AND customer=%s",
                         (order_id, owner)).fetchone()
        if not row:
            raise HTTPException(404, "Order not found")
        return row
