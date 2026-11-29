"""Pipe credentials from Secrets Manager to kubectl without printing them."""
import json
import os
import sys

credentials = json.load(sys.stdin)
print(json.dumps({
    "apiVersion": "v1",
    "kind": "Secret",
    "metadata": {"name": "dispatch-db"},
    "type": "Opaque",
    "stringData": {
        "PGHOST": os.environ["DB_HOST"],
        "PGPORT": "5432",
        "PGDATABASE": "fielddispatch",
        "PGUSER": credentials["username"],
        "PGPASSWORD": credentials["password"],
        "PGSSLMODE": "require",
    },
}))
