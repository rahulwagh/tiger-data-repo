#!/usr/bin/env python3
"""Create the Tiger Cloud data source and import the DORA dashboard into a local Grafana.

Usage:  source .env && python3 grafana/setup.py
Needs:  Grafana on http://localhost:3000 (admin / admin on first start), TIGER_URL in the environment.
The password is read from TIGER_URL and sent only to your local Grafana. It is never printed.
"""
import base64, json, os, sys, urllib.parse, urllib.request

GRAFANA = os.environ.get("GRAFANA_URL", "http://localhost:3000")
AUTH = base64.b64encode(os.environ.get("GRAFANA_AUTH", "admin:admin").encode()).decode()
url = os.environ.get("TIGER_URL")
if not url:
    sys.exit("TIGER_URL is not set. Run: source .env")

u = urllib.parse.urlparse(url)
password = urllib.parse.unquote(u.password or "")
dbname = u.path.lstrip("/") or "tsdb"

def call(method, path, body=None, ok=(200, 201)):
    req = urllib.request.Request(GRAFANA + path, method=method,
        data=json.dumps(body).encode() if body is not None else None,
        headers={"Authorization": "Basic " + AUTH, "Content-Type": "application/json"})
    try:
        with urllib.request.urlopen(req) as r:
            return r.status, json.loads(r.read() or b"{}")
    except urllib.error.HTTPError as e:
        return e.code, json.loads(e.read() or b"{}")

datasource = {
    "name": "TigerCloud", "uid": "tigercloud", "type": "grafana-postgresql-datasource", "access": "proxy",
    "url": f"{u.hostname}:{u.port or 5432}", "user": u.username or "tsdbadmin",
    "database": dbname,
    "jsonData": {"database": dbname, "sslmode": "require", "timescaledb": True, "postgresVersion": 1500, "maxOpenConns": 4},
    "secureJsonData": {"password": password},
}
status, body = call("GET", "/api/datasources/uid/tigercloud")
if status == 200:
    status, body = call("PUT", f"/api/datasources/uid/tigercloud", datasource)
    print("data source updated" if status == 200 else f"data source update failed: {body}")
else:
    status, body = call("POST", "/api/datasources", datasource)
    print("data source created" if status == 200 else f"data source create failed: {body}")

status, body = call("GET", "/api/datasources/uid/tigercloud/health")
print("connection test:", body.get("status", body))

with open(os.path.join(os.path.dirname(__file__), "dora-dashboard.json")) as f:
    dashboard = json.load(f)
dashboard.pop("id", None)
status, body = call("POST", "/api/dashboards/db", {"dashboard": dashboard, "overwrite": True, "folderId": 0})
if status == 200:
    print("dashboard imported:", GRAFANA + body["url"])
else:
    print("dashboard import failed:", body)
