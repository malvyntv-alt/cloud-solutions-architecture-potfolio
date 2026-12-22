import os
from functools import lru_cache
from io import BytesIO
from uuid import UUID, uuid4

import boto3
from botocore.exceptions import BotoCoreError, ClientError
from fastapi import Depends, FastAPI, HTTPException, Request, Response
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import JSONResponse
from PIL import Image, ImageOps

from auth import identity, seller

app = FastAPI(title="Marketplace product media", version="1.0.0")
BUCKET = os.environ["MEDIA_BUCKET"]
MAX_BYTES = 4 * 1024 * 1024
TYPES = {"image/jpeg": "JPEG", "image/png": "PNG"}


@lru_cache
def s3():
    return boto3.client("s3")


@app.exception_handler(BotoCoreError)
@app.exception_handler(ClientError)
async def storage_error(request, exc):
    return JSONResponse(status_code=503, content={"detail": "Media storage unavailable"})


@app.get("/health")
def health():
    return {"status": "ready"}


def store(data, expected, owner):
    try:
        with Image.open(BytesIO(data), formats=[expected]) as source:
            if source.width * source.height > 12_000_000 or getattr(source, "is_animated", False):
                raise HTTPException(422, "Only static images up to 12 megapixels are supported")
            image = ImageOps.exif_transpose(source).convert("RGB")
            image.thumbnail((1600, 1600))
            output = BytesIO()
            image.save(output, format="JPEG", quality=88)
    except (Image.DecompressionBombError, OSError, ValueError, SyntaxError):
        raise HTTPException(422, "Invalid or oversized image") from None
    image_id = uuid4()
    s3().put_object(Bucket=BUCKET, Key=f"uploads/{owner}/{image_id}.jpg",
                    Body=output.getvalue(), ContentType="image/jpeg")
    return {"seller_id": owner, "image_id": image_id, "width": image.width,
            "height": image.height, "url": f"/media/{owner}/{image_id}"}


@app.post("/media", status_code=201)
async def upload(request: Request, owner: UUID = Depends(seller)):
    expected = TYPES.get(request.headers.get("content-type", "").split(";")[0].lower())
    if not expected:
        raise HTTPException(415, "Send raw PNG or JPEG bytes")
    data = bytearray()
    async for chunk in request.stream():
        if len(data) + len(chunk) > MAX_BYTES:
            raise HTTPException(413, "Maximum upload size is 4 MiB")
        data.extend(chunk)
    return await run_in_threadpool(store, data, expected, owner)


@app.get("/media/{seller_id}/{image_id}", dependencies=[Depends(identity)])
def download(seller_id: UUID, image_id: UUID):
    try:
        obj = s3().get_object(Bucket=BUCKET, Key=f"uploads/{seller_id}/{image_id}.jpg")
    except ClientError as exc:
        if exc.response["Error"]["Code"] in ("NoSuchKey", "AccessDenied", "404"):
            raise HTTPException(404, "Image not found") from None
        raise
    with obj["Body"] as stream:
        data = stream.read()
    return Response(data, media_type="image/jpeg",
                    headers={"Cache-Control": "private, max-age=3600", "X-Content-Type-Options": "nosniff"})
