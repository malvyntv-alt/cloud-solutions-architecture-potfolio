"""Run only inside the isolated six-service Compose project."""
import io
import json
import os
import time
from concurrent.futures import ThreadPoolExecutor
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from threading import Thread
from urllib.error import HTTPError
from urllib.request import Request, urlopen
from uuid import uuid4

import boto3
import jwt
from cryptography.hazmat.primitives.asymmetric import rsa
from PIL import Image

assert os.environ["AWS_ENDPOINT_URL"] == "http://aws:5000"
key = rsa.generate_private_key(public_exponent=65537, key_size=2048)
jwk = json.loads(jwt.algorithms.RSAAlgorithm.to_jwk(key.public_key()))
jwk.update(kid=uuid4().hex, alg="RS256", use="sig")


class Keys(BaseHTTPRequestHandler):
    def do_GET(self):
        if os.getenv("GROVE_DEMO") == "true" and self.path == "/session":
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Cache-Control", "no-store")
            self.end_headers()
            self.wfile.write(json.dumps({"token": token(DEMO_ID, True), "ready": seeded}).encode())
            return
        if self.path != "/.well-known/jwks.json":
            return self.send_error(404)
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(json.dumps({"keys": [jwk]}).encode())


def token(subject, seller=False):
    now = int(time.time())
    return jwt.encode({
        "sub": subject, "iss": os.environ["COGNITO_ISSUER"], "iat": now,
        "exp": now + 1200, "token_use": "access", "client_id": "marketplace-test",
        "cognito:groups": ["sellers"] if seller else [],
    }, key, algorithm="RS256", headers={"kid": jwk["kid"]})


def wait_for(check):
    for _ in range(90):
        try:
            if check():
                return
        except (OSError, AssertionError):
            pass
        time.sleep(1)
    raise AssertionError(f"Timed out waiting for {check}")


def call(method, path, actor=None, data=None, status=200, request_id=None, service=None):
    service = service or path.split("/")[1]
    headers = {}
    if actor:
        headers["Authorization"] = "Bearer " + actor
    if request_id:
        headers["Idempotency-Key"] = request_id
    if isinstance(data, bytes):
        headers["Content-Type"] = "image/png"
    elif data is not None:
        headers["Content-Type"] = "application/json"
        data = json.dumps(data).encode()
    request = Request(f"http://{service}:8080{path}", data=data, method=method, headers=headers)
    try:
        response = urlopen(request, timeout=15)
    except HTTPError as exc:
        response = exc
    with response:
        body = response.read()
        assert response.status in (status if isinstance(status, tuple) else (status,)), (method, path, response.status, body[:300])
        if response.headers.get_content_type() == "image/jpeg":
            return Image.open(io.BytesIO(body)).size
        return json.loads(body) if body else None


DEMO_ID = "d7a39026-1728-4cbb-9841-7cb11f411d75"
seeded = False
server = ThreadingHTTPServer(("0.0.0.0", 8090), Keys)
Thread(target=server.serve_forever, daemon=True).start()
wait_for(lambda: urlopen("http://aws:5000/", timeout=3).status == 200)
s3 = boto3.client("s3")
bucket = os.environ["MEDIA_BUCKET"]
s3.create_bucket(Bucket=bucket)
db = boto3.client("dynamodb")
try:
    db.create_table(TableName=os.environ["CART_TABLE"], BillingMode="PAY_PER_REQUEST",
                    AttributeDefinitions=[{"AttributeName": "customer", "AttributeType": "S"}],
                    KeySchema=[{"AttributeName": "customer", "KeyType": "HASH"}])
except db.exceptions.ResourceInUseException:
    pass
events = boto3.client("events")
bus = os.environ["EVENT_BUS"]
if bus not in [b["Name"] for b in events.list_event_buses()["EventBuses"]]:
    events.create_event_bus(Name=bus)
queue = boto3.client("sqs")
url = queue.create_queue(QueueName="orders-" + uuid4().hex)["QueueUrl"]
arn = queue.get_queue_attributes(QueueUrl=url, AttributeNames=["QueueArn"])["Attributes"]["QueueArn"]
events.put_rule(Name="orders", EventBusName=bus,
                EventPattern=json.dumps({"source": ["marketplace.orders"]}))
events.put_targets(Rule="orders", EventBusName=bus, Targets=[{"Id": "test", "Arn": arn}])

for service in ["sellers", "catalog", "cart", "orders", "payments", "media"]:
    wait_for(lambda: call("GET", "/health", service=service)["status"] == "ready")
    call("GET", "/" + service if service in ("catalog", "orders", "cart") else
         {"sellers": "/sellers/me", "media": f"/media/{uuid4()}/{uuid4()}",
          "payments": f"/payments/{uuid4()}"}[service], status=401)
print("PASS readiness and unauthenticated rejection for all six APIs")

if os.getenv("GROVE_DEMO") == "true":
    from threading import Event
    merchant = token(DEMO_ID, True)
    rows = [
        ("Poppy Table Lamp", 14900, "A glossy red dome casts warm light over a desk or side table."),
        ("Ripple Vase", 6800, "Hand-painted stripes follow the ridges of this cream stoneware vase."),
        ("Moss Lounge Chair", 68900, "A low, generous seat in olive boucle with solid oak legs."),
        ("Cloud Mug", 3200, "A chunky handle and a speckled sky blue glaze for your morning coffee."),
        ("Slat Side Table", 22900, "A compact table built from dark walnut slats."),
        ("Honey Glass Bowl", 5600, "Fluted amber glass catches the light on a dining table."),
        ("Checker Throw", 9800, "A soft cotton blanket with bold checks and a fringed edge."),
        ("Loop Sculpture", 8400, "A playful ceramic knot finished in a deep cobalt glaze."),
        ("Moon Paper Lamp", 11200, "A delicate paper shade diffuses light over three slender feet."),
    ]
    if not call("GET", "/catalog", merchant):
        for i, (name, price, description) in enumerate(rows):
            call("POST", "/catalog", merchant, dict(sku=f"GROVE-{i}", name=name,
                 description=description, stock=12, price_cents=price), 201)
        call("PUT", "/sellers/me", merchant, dict(display_name="Grove Studio",
             description="Small collections for everyday living.", version=0), (201,409))
    seeded = True
    print("Grove demo ready")
    Event().wait()

seller_id = str(uuid4())
seller = token(seller_id, True)
other = token(str(uuid4()), True)
buyer = token(str(uuid4()))
profile = {"display_name": "Maple Studio", "version": 0}
call("PUT", "/sellers/me", buyer, profile, 403)
call("PUT", "/sellers/me", seller, profile, 201)
call("PUT", "/sellers/me", seller, profile, 409)
call("PUT", "/sellers/me", seller, dict(profile, version=1, description="Handmade"))
assert call("GET", "/sellers/" + seller_id, buyer)["description"] == "Handmade"
call("GET", "/sellers/me", other, status=404)
print("PASS seller ownership, group membership and optimistic updates")

image = io.BytesIO()
Image.new("RGB", (2000, 1000), "blue").save(image, "PNG")
call("POST", "/media", buyer, image.getvalue(), 403)
call("POST", "/media", seller, b"invalid", 422)
call("POST", "/media", seller, b"x" * (4194304 + 1), 413)
uploaded = call("POST", "/media", seller, image.getvalue(), 201)
assert call("GET", uploaded["url"], buyer) == (1600, 800)
call("GET", f"/media/{uuid4()}/{uploaded['image_id']}", other, status=404)
import metadata_handler
object_key = f"uploads/{seller_id}/{uploaded['image_id']}.jpg"
head = s3.head_object(Bucket=bucket, Key=object_key)
metadata_handler.handler({"Records": [{"s3": {"bucket": {"name": bucket}, "object": {
    "key": object_key, "sequencer": "ABC", "eTag": head["ETag"].strip('"')
}}}]}, None)
metadata_key = "metadata/ABC-" + head["ETag"].strip('"') + ".json"
assert json.load(s3.get_object(Bucket=bucket, Key=metadata_key)["Body"])["key"] == object_key
print("PASS upload validation, resizing, private storage and metadata handler")

listing = call("POST", "/catalog", seller, {"name": "Mug", "image_id": uploaded["image_id"],
               "sku": "MUG", "price_cents": 1200, "stock": 5}, 201)
pid = listing["id"]
assert call("GET", "/sellers/me/inventory", seller)[0]["image_id"] == uploaded["image_id"]
assert call("GET", "/sellers/me/inventory", other) == []


def purchase():
    cart = call("GET", "/cart", buyer)
    cart = call("PUT", f"/cart/items/{pid}?version={cart['version']}", buyer, {"quantity": 2})
    return call("POST", "/orders", buyer, {"cart_version": cart["version"],
                "expected_total_cents": 2400}, 201, str(uuid4()))["id"]


first = purchase()
wait_for(lambda: not call("GET", "/cart", buyer)["items"])
assert call("GET", "/catalog/" + pid, buyer)["stock"] == 3
print("PASS listing, seller inventory, checkout and asynchronous cart clearing")

payment = {"order_id": first, "outcome": "declined"}
rid = str(uuid4())
call("POST", "/payments", other, payment, 404, rid)
call("POST", "/payments", buyer, dict(payment, amount_cents=1), 422, rid)
declined = call("POST", "/payments", buyer, payment, 201, rid)
assert declined["simulated"] and declined["amount_cents"] == 2400
assert call("POST", "/payments", buyer, payment, 200, rid) == declined
assert call("GET", "/orders/" + first, buyer)["status"] == "payment_failed"
assert call("GET", "/catalog/" + pid, buyer)["stock"] == 5
print("PASS decline restores stock exactly once, rejects spoofed totals and unauthorized access")

second = purchase()
payment = {"order_id": second, "outcome": "approved"}
call("POST", "/payments", buyer, payment, 409, rid)
rid = str(uuid4())


def settle(_):
    return call("POST", "/payments", buyer, payment, (200, 201), rid)


with ThreadPoolExecutor(2) as pool:
    receipts = list(pool.map(settle, range(2)))
assert receipts[0] == receipts[1] == call("GET", "/payments/" + second, buyer)
call("GET", "/payments/" + second, other, status=404)
call("POST", "/payments", buyer, dict(payment, outcome="declined"), 409, str(uuid4()))
assert call("GET", "/orders/" + second, buyer)["status"] == "simulated_paid"
assert call("GET", "/catalog/" + pid, buyer)["stock"] == 3
print("PASS concurrent payment replay, receipt privacy and order state")

seen = set()


def received():
    for message in queue.receive_message(QueueUrl=url, MaxNumberOfMessages=10).get("Messages", []):
        event = json.loads(message["Body"])
        assert event["detail-type"] == "OrderCreated"
        assert event["detail"]["status"] == "pending_payment"
        seen.add(event["detail"]["order_id"])
    return {first, second} <= seen


wait_for(received)
print("PASS both original order events reached the emulated SQS queue")
