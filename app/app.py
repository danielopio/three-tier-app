import os

from flask import Flask, jsonify

app = Flask(__name__)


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


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=int(os.environ.get("PORT", "8080")))
