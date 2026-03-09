from flask import Flask, jsonify, request
import os
import socket
import datetime

app = Flask(__name__)

# Config injected via ConfigMap/Secret (K8s best practice)
APP_ENV = os.environ.get("APP_ENV", "development")
APP_VERSION = os.environ.get("APP_VERSION", "1.0.0")
DB_HOST = os.environ.get("DB_HOST", "localhost")
SECRET_KEY = os.environ.get("SECRET_KEY", "dev-secret")  # injected from K8s Secret


@app.route("/")
def index():
    return jsonify({
        "service": "k8s-platform-demo",
        "version": APP_VERSION,
        "environment": APP_ENV,
        "pod": socket.gethostname(),  # shows which pod handled the request (great for demo!)
        "timestamp": datetime.datetime.utcnow().isoformat()
    })


@app.route("/health/live")
def liveness():
    """Kubernetes liveness probe — is the app alive?"""
    return jsonify({"status": "alive"}), 200


@app.route("/health/ready")
def readiness():
    """Kubernetes readiness probe — is the app ready to serve traffic?"""
    return jsonify({
        "status": "ready",
        "environment": APP_ENV,
        "db_host": DB_HOST
    }), 200


@app.route("/api/items", methods=["GET"])
def get_items():
    """Sample API endpoint to demonstrate a real workload."""
    items = [
        {"id": 1, "name": "Widget A", "category": "hardware"},
        {"id": 2, "name": "Widget B", "category": "software"},
        {"id": 3, "name": "Widget C", "category": "hardware"},
    ]
    return jsonify({"items": items, "count": len(items), "served_by": socket.gethostname()})


@app.route("/api/items/<int:item_id>", methods=["GET"])
def get_item(item_id):
    """Get single item — demonstrates path parameter routing."""
    if item_id < 1 or item_id > 3:
        return jsonify({"error": "Item not found"}), 404
    return jsonify({"id": item_id, "name": f"Widget {item_id}", "served_by": socket.gethostname()})


@app.route("/api/env")
def env_info():
    """Shows environment config — demonstrates ConfigMap injection."""
    return jsonify({
        "app_env": APP_ENV,
        "app_version": APP_VERSION,
        "db_host": DB_HOST,
        "pod_name": socket.gethostname(),
        "note": "SECRET_KEY is injected from a Kubernetes Secret (not shown)"
    })


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=5000, debug=(APP_ENV == "development"))
