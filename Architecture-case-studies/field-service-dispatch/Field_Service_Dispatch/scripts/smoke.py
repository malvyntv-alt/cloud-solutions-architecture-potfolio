"""Exercise the write flow against a freshly seeded dispatch database."""
import concurrent.futures
import json
import os
import urllib.error
import urllib.request

BASE_URL = os.environ.get("DISPATCH_URL", "http://127.0.0.1:8080")


def request(path, body=None):
    payload = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(
        BASE_URL + path, data=payload,
        method="PATCH" if payload else "GET",
        headers={"Content-Type": "application/json"},
    )
    try:
        response = urllib.request.urlopen(req, timeout=10)
    except urllib.error.HTTPError as exc:
        response = exc
    with response:
        return response.status, json.load(response)


def change(version, status, actor, technician=None):
    body = dict(version=version, status=status, actor=actor)
    if technician:
        body["technician"] = technician
    return request("/work-orders/1", body)


def main():
    for path in ("/healthz", "/readyz", "/work-orders"):
        status, _ = request(path)
        assert status == 200, (path, status)
        print(f"GET {path}: {status}")

    with concurrent.futures.ThreadPoolExecutor(max_workers=2) as pool:
        writes = list(pool.map(
            lambda tech: change(0, "assigned", "dispatcher-demo", tech),
            ("tech-1", "tech-2"),
        ))
    codes = sorted(status for status, _ in writes)
    assert codes == [200, 409], writes
    print(f"Concurrent assignments at version 0: {codes}")
    assert change(1, "completed", "technician-demo")[0] == 409
    print("Invalid assigned → completed transition: 409")
    assert change(1, "assigned", "dispatcher-demo", "tech-3")[0] == 200
    assert change(2, "in_progress", "technician-demo")[0] == 200
    assert change(3, "completed", "technician-demo")[0] == 200

    status, events = request("/work-orders/1/history")
    assert status == 200
    assert [event["version"] for event in events] == [1, 2, 3, 4]
    assert [event["new_status"] for event in events] == [
        "assigned", "assigned", "in_progress", "completed",
    ]
    assert events[1]["old_technician"] in {"tech-1", "tech-2"}
    assert events[1]["new_technician"] == "tech-3"
    print("History versions 1–4: assigned, reassigned, in_progress, completed")

    status, rows = request("/reports/completion")
    assert status == 200 and len(rows) == 1, rows
    row = rows[0]
    assert (row["region"], row["technician"], row["customer"], row["job_type"]) == (
        "DFW", "tech-3", "Northstar", "repair",
    )
    assert row["completed_jobs"] == 1
    assert 0 <= row["median_work_elapsed_seconds"] <= row["median_customer_wait_seconds"]
    print("Manager report:", json.dumps(row, sort_keys=True))
    assert request("/reports/completion?region=DFW&job_type=repair") == (200, rows)
    assert request("/reports/completion?region=Austin") == (200, [])
    print("Manager report filters: matching and nonmatching queries passed")


if __name__ == "__main__":
    main()
