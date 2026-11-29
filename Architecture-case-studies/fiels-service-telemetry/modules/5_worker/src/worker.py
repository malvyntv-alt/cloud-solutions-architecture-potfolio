import json
import logging
import os
from decimal import Decimal

import boto3
from botocore.exceptions import ClientError

log = logging.getLogger(__name__)
table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])
required = ("technicianId", "eventId", "eventType")


def handler(event, context):
    failures = []
    for record in event["Records"]:
        try:
            item = json.loads(record["body"], parse_float=Decimal)
            if not isinstance(item, dict) or any(
                not isinstance(item.get(key), str) or not item[key].strip()
                for key in required
            ):
                raise ValueError("Missing required event fields")
            table.put_item(
                Item=item,
                ConditionExpression="attribute_not_exists(eventId)",
            )
        except ClientError as error:
            code = error.response["Error"]["Code"]
            if code != "ConditionalCheckFailedException":
                log.warning("DynamoDB write failed (%s)", code)
                failures.append({"itemIdentifier": record["messageId"]})
        except (ValueError, TypeError):
            log.warning("Invalid telemetry event")
            failures.append({"itemIdentifier": record["messageId"]})
    return {"batchItemFailures": failures}
