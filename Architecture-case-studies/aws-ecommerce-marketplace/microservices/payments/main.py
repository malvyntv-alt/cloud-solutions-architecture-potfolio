import os
from typing import Literal
from uuid import UUID, uuid4

import psycopg
from fastapi import Depends, FastAPI, Header, HTTPException, Response
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict

from auth import identity
from db import connect

app = FastAPI(title="Marketplace payment simulator", version="1.0.0")
COLUMNS = "id, order_id, amount_cents, outcome, created_at"


class Simulation(BaseModel):
    model_config = ConfigDict(extra="forbid")
    order_id: UUID
    outcome: Literal["approved", "declined"]


def customer(claims=Depends(identity)) -> UUID:
    return UUID(claims["sub"])


@app.exception_handler(psycopg.Error)
async def database_error(request, exc):
    return JSONResponse(status_code=503, content={"detail": "Payment storage unavailable"})


@app.get("/health")
def health():
    with connect() as db:
        db.execute("SELECT id FROM payments.receipts LIMIT 0")
    return {"status": "ready", "simulation_enabled": os.getenv("SIMULATE_PAYMENTS") == "true"}


def receipt(db, buyer, order_id):
    row = db.execute(
        f"SELECT {COLUMNS} FROM payments.receipts WHERE customer=%s AND order_id=%s",
        (buyer, order_id),
    ).fetchone()
    if not row:
        raise HTTPException(404, "Receipt not found")
    return {**row, "currency": "USD", "simulated": True}


@app.post("/payments", status_code=201)
def simulate(body: Simulation, response: Response, idempotency_key: UUID = Header(),
             buyer: UUID = Depends(customer)):
    if os.getenv("SIMULATE_PAYMENTS") != "true":
        raise HTTPException(403, "Payment simulation is disabled")
    try:
        with connect() as db:
            result = db.execute(
                "SELECT payments.simulate(%s,%s,%s,%s,%s) AS result",
                (buyer, body.order_id, idempotency_key, uuid4(), body.outcome),
            ).fetchone()["result"]
            if result == "missing":
                raise HTTPException(404, "Order not found")
            if result == "conflict":
                raise HTTPException(409, "Order already settled")
            if result == "replay":
                response.status_code = 200
            return receipt(db, buyer, body.order_id)
    except psycopg.errors.UniqueViolation:
        raise HTTPException(409, "Idempotency key already used") from None


@app.get("/payments/{order_id}")
def get_receipt(order_id: UUID, buyer: UUID = Depends(customer)):
    with connect() as db:
        return receipt(db, buyer, order_id)
