import json
import logging
import os
from functools import lru_cache

import boto3
import psycopg
from botocore.config import Config
from botocore.exceptions import BotoCoreError, ClientError

from db import connect

log = logging.getLogger("orders")
TABLE = os.environ["CART_TABLE"]


@lru_cache
def aws(service):
    return boto3.client(service, region_name=os.getenv("AWS_REGION") or os.getenv("AWS_DEFAULT_REGION"),
                        config=Config(connect_timeout=2, read_timeout=3,
                                      retries={"total_max_attempts": 2}))


def clear(row):
    try:
        aws("dynamodb").update_item(
            TableName=TABLE, Key={"customer": {"S": str(row["customer"])}},
            ConditionExpression="#v = :old",
            UpdateExpression="SET #v = #v + :one, #items = :empty",
            ExpressionAttributeNames={"#v": "version", "#items": "items"},
            ExpressionAttributeValues={":old": {"N": str(row["cart_version"])},
                                       ":one": {"N": "1"}, ":empty": {"M": {}}},
        )
    except ClientError as exc:
        # A newer cart belongs to the shopper. Never overwrite it on a retry.
        if exc.response["Error"]["Code"] != "ConditionalCheckFailedException":
            raise


def publish(row):
    detail = {"order_id": str(row["order_id"]), "total_cents": row["total_cents"],
              "currency": "USD", "status": "pending_payment"}
    result = aws("events").put_events(Entries=[{
        "EventBusName": os.environ["EVENT_BUS"], "Source": "marketplace.orders",
        "DetailType": "OrderCreated", "Detail": json.dumps(detail),
    }])
    if result["FailedEntryCount"] or not result["Entries"][0].get("EventId"):
        raise RuntimeError("EventBridge rejected the entry")


def deliver_one():
    # Multiple Fargate tasks can drain the same durable queue.
    with connect() as db:
        row = db.execute("""
            SELECT o.*, p.customer, p.cart_version, p.total_cents
            FROM orders.outbox o JOIN orders.purchases p ON p.id=o.order_id
            WHERE due <= now() ORDER BY due, kind LIMIT 1
            FOR UPDATE OF o SKIP LOCKED
        """).fetchone()
        if not row:
            return False
        key = (row["order_id"], row["kind"])
        try:
            (publish if row["kind"] == "publish" else clear)(row)
        except (BotoCoreError, ClientError, RuntimeError) as exc:
            log.warning("Retrying %s for %s after %s", row["kind"], row["order_id"], type(exc).__name__)
            db.execute("""
                UPDATE orders.outbox SET attempts=attempts+1,
                    due=now()+make_interval(secs => %s)
                WHERE order_id=%s AND kind=%s
            """, (min(300, 2 ** min(9, row["attempts"] + 1)), *key))
        else:
            db.execute("DELETE FROM orders.outbox WHERE order_id=%s AND kind=%s", key)
        return True


def drain(stop):
    while not stop.is_set():
        try:
            if deliver_one():
                continue
        except (psycopg.Error, BotoCoreError, ClientError):
            log.warning("Outbox storage unavailable")
        stop.wait(3)
