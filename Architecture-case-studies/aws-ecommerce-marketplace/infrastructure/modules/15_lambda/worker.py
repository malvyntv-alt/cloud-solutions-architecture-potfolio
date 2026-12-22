import json


def handler(event, context):
    for record in event["Records"]:
        print(json.dumps({"order_event_id": json.loads(record["body"])["id"]}))
