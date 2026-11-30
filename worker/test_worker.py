import json
import os
import sys
import types

os.environ.setdefault("DB_HOST", "localhost")
os.environ.setdefault("DB_PORT", "5432")
os.environ.setdefault("DB_NAME", "appdb")
os.environ.setdefault("DB_USER", "appadmin")
os.environ.setdefault("DB_PASSWORD", "localtestpw")
os.environ.setdefault("EVENT_BUS_NAME", "unused-locally")

sys.path.insert(0, os.environ.get("WORKER_DIR", "worker"))
import worker


class FakeEvents:
    def put_events(self, Entries):
        print("event published:", Entries[0]["Detail"])
        return {}


worker.boto3 = types.SimpleNamespace(client=lambda service, region_name=None: FakeEvents())

good = {"Records": [{"body": json.dumps({"order_id": "test-order-1", "label": "book", "amount": 25})}]}
worker.handler(good, None)
worker.handler(good, None)
print("duplicate delivered")

with worker.connect() as conn:
    with conn.cursor() as cur:
        cur.execute("SELECT count(*) FROM orders WHERE id = 'test-order-1'")
        count = cur.fetchone()[0]
print("rows for test-order-1:", count)
assert count == 1, "idempotency FAILED"
print("idempotency PASS")

bad = {"Records": [{"body": json.dumps({"order_id": "bad-1", "label": "broken", "amount": -5})}]}
try:
    worker.handler(bad, None)
    print("poison was NOT raised - FAIL")
except ValueError:
    print("poison raised as expected PASS")

worker.status_handler({"order_id": "test-order-1", "status": "confirmed"}, None)
with worker.connect() as conn:
    with conn.cursor() as cur:
        cur.execute("SELECT status FROM orders WHERE id = 'test-order-1'")
        print("status after status_handler:", cur.fetchone()[0])
print("ALL LOCAL TESTS DONE")

