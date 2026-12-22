from uuid import UUID

import psycopg
from fastapi import Depends, FastAPI, HTTPException, Query, Response
from fastapi.responses import JSONResponse
from pydantic import BaseModel, ConfigDict, Field

from auth import identity, seller
from db import connect

app = FastAPI(title="Marketplace sellers", version="1.0.0")


class Profile(BaseModel):
    model_config = ConfigDict(extra="forbid", str_strip_whitespace=True)
    display_name: str = Field(min_length=1, max_length=100)
    description: str = Field(default="", max_length=2000)
    version: int = Field(strict=True, ge=0, le=2**63 - 1)


@app.exception_handler(psycopg.Error)
async def database_error(request, exc):
    return JSONResponse(status_code=503, content={"detail": "Seller storage unavailable"})


@app.get("/health")
def health():
    with connect() as db:
        db.execute("SELECT seller_id FROM sellers.profiles LIMIT 0")
        db.execute("SELECT id FROM sellers.inventory LIMIT 0")
    return {"status": "ready"}


@app.put("/sellers/me")
def save(profile: Profile, response: Response, owner: UUID = Depends(seller)):
    with connect() as db:
        if profile.version == 0:
            row = db.execute(
                """INSERT INTO sellers.profiles(seller_id,display_name,description)
                   VALUES (%s,%s,%s) ON CONFLICT DO NOTHING RETURNING *""",
                (owner, profile.display_name, profile.description),
            ).fetchone()
            response.status_code = 201
        else:
            row = db.execute(
                """UPDATE sellers.profiles SET display_name=%s, description=%s, version=version+1
                   WHERE seller_id=%s AND version=%s RETURNING *""",
                (profile.display_name, profile.description, owner, profile.version),
            ).fetchone()
        if not row:
            raise HTTPException(409, "Reload the profile before editing")
        return row


def find(seller_id):
    with connect() as db:
        row = db.execute("SELECT * FROM sellers.profiles WHERE seller_id=%s", (seller_id,)).fetchone()
        if not row:
            raise HTTPException(404, "Seller not found")
        return row


@app.get("/sellers/me")
def mine(owner: UUID = Depends(seller)):
    return find(owner)


@app.get("/sellers/me/inventory")
def inventory(owner: UUID = Depends(seller), limit: int = Query(50, ge=1, le=100),
              after: UUID | None = None):
    with connect() as db:
        return db.execute(
            """SELECT * FROM sellers.inventory WHERE seller_id=%s
               AND (%s::uuid IS NULL OR id > %s::uuid) ORDER BY id LIMIT %s""",
            (owner, after, after, limit),
        ).fetchall()


@app.get("/sellers/{seller_id}", dependencies=[Depends(identity)])
def storefront(seller_id: UUID):
    return find(seller_id)
