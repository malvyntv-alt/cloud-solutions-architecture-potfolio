"""Provision the disposable Compose table only. Never shipped in the API image."""
import time

import boto3
from botocore.exceptions import EndpointConnectionError

db = boto3.client("dynamodb", endpoint_url="http://dynamo:8000")
deadline = time.monotonic() + 120
while True:
    try:
        db.create_table(
            TableName="local-cart",
            BillingMode="PAY_PER_REQUEST",
            AttributeDefinitions=[{"AttributeName": "customer", "AttributeType": "S"}],
            KeySchema=[{"AttributeName": "customer", "KeyType": "HASH"}],
        )
        break
    except db.exceptions.ResourceInUseException:
        break
    except EndpointConnectionError:
        if time.monotonic() >= deadline:
            raise
        time.sleep(1)
db.get_waiter("table_exists").wait(TableName="local-cart", WaiterConfig={"Delay": 1})
