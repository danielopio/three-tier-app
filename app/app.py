import json
import os
import uuid

import boto3
import psycopg
from flask import Flask, jsonify, request

app = Flask(__name__)


def db_password():
    arn = os.environ.get("DB_SECRET_ARN")
    if arn:
        client = boto3.client(
            "secretsmanager",
            region_name=os.environ.get("AWS_REGION", "us-east-2"),
        )
        secret = client.get_secret_value(SecretId=arn)
        return json.loads(secret["SecretString"])["password"]
    return os.environ["DB_PASSWORD"]


def connect():
    return psycopg.connect(
        host=os.environ["DB_HOST"],
        port=int(os.environ.get("DB_PORT", "5432")),
        dbname=os.environ.get("DB_NAME", "appdb"),
        user=os.environ.get("DB_USER", "appadmin"),
        password=db_password(),
    )


@app.get("/")
def index():
    return (
        "<h1>Three-tier app is live</h1>"
        "<p>Project 2 of Daniel Opio's cloud engineering portfolio: "
        "a Dockerized app on ECS Fargate behind an application load "
        "balancer, running in private subnets.</p>"
    )


@app.get("/health")
def health():
    return jsonify(status="ok")


@app.get("/visits")
def visits():
    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute(
                "CREATE TABLE IF NOT EXISTS visits ("
                "id serial PRIMARY KEY, "
                "visited_at timestamptz NOT NULL DEFAULT now(), "
                "label text NOT NULL)"
            )
            cur.execute(
                "INSERT INTO visits (label) VALUES (%s)",
                ("hello from the app",),
            )
            cur.execute(
                "SELECT id, visited_at, label FROM visits "
                "ORDER BY id DESC LIMIT 10"
            )
            rows = cur.fetchall()
        conn.commit()
    items = "".join(
        "<li>#" + str(r[0]) + " - " + r[1].isoformat() + " - " + r[2] + "</li>"
        for r in rows
    )
    return (
        "<h1>Visits</h1>"
        "<p>Each load writes one row to RDS PostgreSQL and reads "
        "the latest rows back:</p><ul>" + items + "</ul>"
    )


@app.route("/orders", methods=["POST"])
def create_order():
    data = request.get_json(force=True, silent=True) or {}
    label = data.get("label")
    amount = data.get("amount")
    if not label or amount is None:
        return jsonify({"error": "label and amount are required"}), 400
    order_id = uuid.uuid4().hex
    sqs = boto3.client("sqs", region_name=os.environ.get("AWS_REGION", "us-east-2"))
    sqs.send_message(
        QueueUrl=os.environ["ORDER_QUEUE_URL"],
        MessageBody=json.dumps({"order_id": order_id, "label": label, "amount": amount}),
    )
    return jsonify({"order_id": order_id, "status": "received"}), 201


@app.route("/orders/<order_id>")
def get_order(order_id):
    with connect() as conn:
        with conn.cursor() as cur:
            cur.execute("CREATE TABLE IF NOT EXISTS orders (id text PRIMARY KEY, label text NOT NULL, amount numeric(10, 2) NOT NULL, status text NOT NULL DEFAULT 'stored', created_at timestamptz NOT NULL DEFAULT now())")
            cur.execute("SELECT id, label, amount, status FROM orders WHERE id = %s", (order_id,))
            row = cur.fetchone()
    if row is None:
        return jsonify({"error": "order not found or not stored yet"}), 404
    return jsonify({"order_id": row[0], "label": row[1], "amount": str(row[2]), "status": row[3]})

if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "8080")))


