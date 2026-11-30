import json
import os

import boto3
import psycopg
from flask import Flask, jsonify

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


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "8080")))
