from uuid import UUID, uuid4

import psycopg
from fastapi import Depends, FastAPI, HTTPException, Query
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field

from auth import identity, seller
from db import connect

app = FastAPI(title="Marketplace catalog", version="1.0.0")


class Details(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    image_id: UUID | None = None
    name: str = Field(min_length=1, max_length=160)
    description: str = Field(default="", max_length=4000)
    price_cents: int = Field(strict=True, gt=0, le=2_147_483_647)
    stock: int = Field(strict=True, ge=0, le=2_147_483_647)


class NewProduct(Details):
    sku: str = Field(pattern=r"^[A-Za-z0-9._-]{1,64}$")


class Replacement(Details):
    version: int = Field(strict=True, ge=1, le=2**63 - 1)


class Product(NewProduct):
    active: bool
    id: UUID
    seller_id: UUID
    version: int


@app.exception_handler(psycopg.Error)
async def database_error(request, exc):
    return JSONResponse(status_code=503, content={"detail": "Catalog database unavailable"})


@app.get("/health")
def health():
    with connect() as db:
        db.execute("SELECT id FROM catalog.products LIMIT 0")
    return {"status": "ready"}


@app.get("/catalog", response_model=list[Product], dependencies=[Depends(identity)])
def browse(q: str = Query("", max_length=160), limit: int = Query(20, ge=1, le=100),
           after: UUID | None = None):
    with connect() as db:
        return db.execute(
            """SELECT * FROM catalog.products WHERE active
               AND strpos(lower(name), lower(%s)) > 0
               AND (%s::uuid IS NULL OR id > %s::uuid)
               ORDER BY id LIMIT %s""", (q.strip(), after, after, limit)
        ).fetchall()


@app.get("/catalog/{product_id}", response_model=Product, dependencies=[Depends(identity)])
def get_product(product_id: UUID):
    with connect() as db:
        product = db.execute(
            "SELECT * FROM catalog.products WHERE active AND id = %s", (product_id,)
        ).fetchone()
    if not product:
        raise HTTPException(404, "Product not found")
    return product


@app.post("/catalog", response_model=Product, status_code=201)
def create(product: NewProduct, owner: UUID = Depends(seller)):
    with connect() as db:
        row = db.execute(
            """INSERT INTO catalog.products
               (id, seller_id, sku, name, description, price_cents, stock, image_id)
               VALUES (%s,%s,%s,%s,%s,%s,%s,%s)
               ON CONFLICT (seller_id, sku) DO NOTHING RETURNING *""",
            (uuid4(), owner, product.sku, product.name, product.description,
             product.price_cents, product.stock, product.image_id),
        ).fetchone()
        if not row:
            raise HTTPException(409, "SKU already used by this seller")
        return row


def check_write(db, product_id, owner):
    exists = db.execute(
        "SELECT 1 FROM catalog.products WHERE active AND id=%s AND seller_id=%s",
        (product_id, owner),
    ).fetchone()
    if exists:
        raise HTTPException(409, "Stale version. Reload the product before editing.")
    raise HTTPException(404, "Product not found")


@app.put("/catalog/{product_id}", response_model=Product)
def replace(product_id: UUID, product: Replacement, owner: UUID = Depends(seller)):
    with connect() as db:
        row = db.execute(
            """UPDATE catalog.products SET name=%s, description=%s, price_cents=%s,
               stock=%s, image_id=%s, version=version+1
               WHERE id=%s AND seller_id=%s AND version=%s AND active RETURNING *""",
            (product.name, product.description, product.price_cents, product.stock, product.image_id,
             product_id, owner, product.version),
        ).fetchone()
        if not row:
            check_write(db, product_id, owner)
        return row


@app.delete("/catalog/{product_id}", status_code=204)
def archive(product_id: UUID, version: int = Query(ge=1, le=2**63 - 1),
            owner: UUID = Depends(seller)):
    with connect() as db:
        result = db.execute(
            """UPDATE catalog.products SET active=false, version=version+1
               WHERE id=%s AND seller_id=%s AND version=%s AND active""",
            (product_id, owner, version),
        )
        if not result.rowcount:
            check_write(db, product_id, owner)
