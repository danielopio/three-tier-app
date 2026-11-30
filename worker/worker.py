import json
import os

import boto3
import psycopg

CREATE_TABLE = """
CREATE TABLE IF NOT EXISTS orders (
    id         text PRIMARY KEY,
    label      text NOT NULL,
    amount     numeric(10, 2) NOT NULL,
    status     text NOT NULL DEFAULT 'stored',
    created_at timestamptz NOT NULL DEFAULT now()
)
"""


def db_password():
    arn = os.environ.get("DB_SECRET_ARN")
    if arn:
        client = boto3.client("secretsmanager", region_name=os.environ.get("AWS_REGION", "us-east-2"))
        secret = json.loads(client.get_secret_value(SecretId=arn)["SecretString"])
        return secret["password"]
    return os.environ["DB_PASSWORD"]


def connect():
    return psycopg.connect(
        host=os.environ["DB_HOST"],
        port=int(os.environ.get("DB_PORT", "5432")),
        dbname=os.environ["DB_NAME"],
        user=os.environ["DB_USER"],
        password=db_password(),
    )


def store_order(order):
    order_id = order["order_id"]
    label = order["label"]
    amount = order["amount"]
    if not label or amount is None or float(amount) <= 0:
        raise ValueError("invalid order: label and a positive amount are required")
    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute(CREATE_TABLE)
            cur.execute(
                "INSERT INTO orders (id, label, amount, status) VALUES (%s, %s, %s, 'stored') ON CONFLICT (id) DO NOTHING",
                (order_id, label, amount),
            )
    events = boto3.client("events", region_name=os.environ.get("AWS_REGION", "us-east-2"))
    events.put_events(
        Entries=[
            {
                "Source": "three-tier-app.orders",
                "DetailType": "OrderStored",
                "Detail": json.dumps({"order_id": order_id}),
                "EventBusName": os.environ["EVENT_BUS_NAME"],
            }
        ]
    )
    return {"order_id": order_id, "stored": True}


def handler(event, context):
    for record in event.get("Records", []):
        order = json.loads(record["body"])
        store_order(order)
    return {"ok": True}


def status_handler(event, context):
    order_id = event["order_id"]
    status = event["status"]
    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute(CREATE_TABLE)
            cur.execute("UPDATE orders SET status = %s WHERE id = %s", (status, order_id))
    return {"order_id": order_id, "status": status}
