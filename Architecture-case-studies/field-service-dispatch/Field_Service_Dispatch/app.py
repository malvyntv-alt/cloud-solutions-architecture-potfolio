import json
import os
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from urllib.parse import parse_qs, urlsplit

import psycopg
from psycopg.rows import dict_row

TRANSITIONS = {
    "open": {"assigned"},
    "assigned": {"assigned", "in_progress"},
    "in_progress": {"in_progress", "completed"},
    "completed": set(),
}


def connect():
    return psycopg.connect(connect_timeout=3, row_factory=dict_row)


def report(db, filters):
    return db.execute("""
        SELECT region, technician, customer, job_type, count(*) AS completed_jobs,
               percentile_cont(0.5) WITHIN GROUP (
                   ORDER BY extract(epoch FROM completed_at - created_at)
               ) AS median_customer_wait_seconds,
               percentile_cont(0.9) WITHIN GROUP (
                   ORDER BY extract(epoch FROM completed_at - created_at)
               ) AS p90_customer_wait_seconds,
               percentile_cont(0.5) WITHIN GROUP (
                   ORDER BY extract(epoch FROM completed_at - started_at)
               ) AS median_work_elapsed_seconds,
               percentile_cont(0.9) WITHIN GROUP (
                   ORDER BY extract(epoch FROM completed_at - started_at)
               ) AS p90_work_elapsed_seconds
        FROM work_orders WHERE status = 'completed'
          AND region = coalesce(%(region)s, region)
          AND technician = coalesce(%(technician)s, technician)
          AND customer = coalesce(%(customer)s, customer)
          AND job_type = coalesce(%(job_type)s, job_type)
        GROUP BY region, technician, customer, job_type
        ORDER BY region, technician, customer, job_type
    """, filters).fetchall()


def change_work_order(db, order_id, body):
    version = body.get("version")
    status = body.get("status")
    actor = body.get("actor")
    technician = body.get("technician")
    if (type(version) is not int or version < 0 or not isinstance(status, str)
            or not isinstance(actor, str) or not actor.strip()
            or ("technician" in body and
                (not isinstance(technician, str) or not technician.strip()))):
        return 400, {"error": "Supply version, status, actor and technician when assigning"}

    order = db.execute(
        "SELECT * FROM work_orders WHERE id = %s FOR UPDATE", (order_id,)
    ).fetchone()
    if order is None:
        return 404, {"error": "Unknown work order"}
    if order["version"] != version:
        return 409, {"error": "Stale version", "current_version": order["version"]}
    if status not in TRANSITIONS[order["status"]]:
        return 409, {"error": "Invalid status transition"}
    if technician is not None and status != order["status"] and status != "assigned":
        return 400, {"error": "Change technician separately from progress updates"}
    technician = technician or order["technician"]
    if technician is None:
        return 400, {"error": "Technician is required"}
    if status == order["status"] and technician == order["technician"]:
        return 409, {"error": "No assignment or status change"}

    changed = db.execute("""
        UPDATE work_orders
        SET technician = %s, status = %s, version = version + 1,
            started_at = CASE WHEN %s = 'in_progress'
                              THEN coalesce(started_at, now()) ELSE started_at END,
            completed_at = CASE WHEN %s = 'completed' THEN now() END
        WHERE id = %s RETURNING *
    """, (technician, status, status, status, order_id)).fetchone()
    db.execute("""
        INSERT INTO work_order_events
            (work_order_id, version, actor, old_status, new_status,
             old_technician, new_technician)
        VALUES (%s, %s, %s, %s, %s, %s, %s)
    """, (order_id, changed["version"], actor, order["status"], status,
          order["technician"], technician))
    return 200, changed


class DispatchHandler(BaseHTTPRequestHandler):
    def send_json(self, status, body):
        payload = json.dumps(body, default=str).encode()
        self.send_response(status)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(payload)))
        self.end_headers()
        self.wfile.write(payload)

    def do_GET(self):
        url = urlsplit(self.path)
        path = url.path
        if path == "/healthz":
            self.send_json(200, {"status": "ok"})
            return
        parts = path.strip("/").split("/")
        is_history = (len(parts) == 3 and parts[0] == "work-orders"
                      and parts[1].isascii() and parts[1].isdigit()
                      and len(parts[1]) <= 9 and parts[2] == "history")
        if path not in {"/readyz", "/work-orders", "/reports/completion"} and not is_history:
            self.send_json(404, {"error": "Unknown route"})
            return
        try:
            with connect() as db:
                if path == "/readyz":
                    db.execute("SELECT id FROM work_orders LIMIT 1")
                    body = {"status": "ready"}
                elif path == "/work-orders":
                    body = db.execute("SELECT * FROM work_orders ORDER BY id").fetchall()
                elif path == "/reports/completion":
                    query = parse_qs(url.query)
                    filters = {
                        key: query.get(key, [None])[0]
                        for key in ("region", "technician", "customer", "job_type")
                    }
                    body = report(db, filters)
                else:
                    body = db.execute("""
                        SELECT * FROM work_order_events WHERE work_order_id = %s
                        ORDER BY version
                    """, (int(parts[1]),)).fetchall()
            self.send_json(200, body)
        except psycopg.Error as exc:
            self.log_error("Database operation failed (%s)", type(exc).__name__)
            self.send_json(503, {"error": "Database unavailable"})

    def do_PATCH(self):
        parts = urlsplit(self.path).path.strip("/").split("/")
        if (len(parts) != 2 or parts[0] != "work-orders" or not parts[1].isascii()
                or not parts[1].isdigit() or len(parts[1]) > 9):
            self.send_json(404, {"error": "Unknown route"})
            return
        try:
            size = int(self.headers.get("Content-Length", "0"))
            if not 0 < size <= 16_384:
                raise ValueError("Invalid body size")
            body = json.loads(self.rfile.read(size))
            if not isinstance(body, dict):
                raise ValueError("Object required")
        except (ValueError, UnicodeError):
            self.send_json(400, {"error": "Expected a JSON object of at most 16 KiB"})
            return
        try:
            with connect() as db:
                status, result = change_work_order(db, int(parts[1]), body)
            self.send_json(status, result)
        except psycopg.Error as exc:
            self.log_error("Database operation failed (%s)", type(exc).__name__)
            self.send_json(503, {"error": "Database unavailable"})


if __name__ == "__main__":
    ThreadingHTTPServer(("0.0.0.0", int(os.getenv("PORT", "8080"))),
                        DispatchHandler).serve_forever()
