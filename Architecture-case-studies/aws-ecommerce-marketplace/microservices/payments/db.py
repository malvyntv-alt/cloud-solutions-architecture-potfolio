import os

import boto3
import psycopg
from psycopg.rows import dict_row


def connect():
    if os.getenv("DB_HOST"):
        host = os.environ["DB_HOST"]
        token = boto3.client("rds").generate_db_auth_token(
            DBHostname=host, Port=5432, DBUsername="payments"
        )
        return psycopg.connect(
            host=host, port=5432, user="payments", dbname="marketplace",
            password=token, sslmode="verify-full",
            sslrootcert="/etc/ssl/certs/ca-certificates.crt",
            row_factory=dict_row, connect_timeout=5,
        )
    return psycopg.connect(os.environ["DATABASE_URL"], row_factory=dict_row, connect_timeout=5)
