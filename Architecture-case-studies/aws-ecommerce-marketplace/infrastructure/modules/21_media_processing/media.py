import json
import boto3

s3 = boto3.client("s3")


def handler(event, context):
    for record in event["Records"]:
        item = record["s3"]["object"]
        s3.put_object(Bucket=record["s3"]["bucket"]["name"],
                      Key=f"metadata/{item['sequencer']}-{item['eTag']}.json",
                      Body=json.dumps(item), ContentType="application/json")
