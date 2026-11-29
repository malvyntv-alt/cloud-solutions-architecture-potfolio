"""Send synthetic events to a deployed portfolio API."""
import argparse
import json
import os
import time
import uuid
from concurrent.futures import ThreadPoolExecutor
from urllib.error import URLError
from urllib.parse import urlsplit
from urllib.request import Request, urlopen


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("url")
    parser.add_argument("--count", type=int, default=100)
    parser.add_argument("--workers", type=int, default=1)
    parser.add_argument("--duplicate", action="store_true")
    args = parser.parse_args()
    token = os.getenv("TELEMETRY_TOKEN")
    if urlsplit(args.url).scheme != "https" or not token:
        parser.error("Provide an HTTPS URL and set TELEMETRY_TOKEN")
    if args.count < 1 or not 1 <= args.workers <= 20:
        parser.error("Set a positive count and 1 to 20 workers")
    run_id = uuid.uuid4().hex

    def send(index):
        event_id = f"{run_id}-{0 if args.duplicate else index}"
        event = {
            "eventId": event_id,
            "technicianId": f"tech-{0 if args.duplicate else index % 10:03d}",
            "eventType": "JOB_COMPLETED",
        }
        request = Request(
            args.url, data=json.dumps(event).encode(),
            headers={"Authorization": f"Bearer {token}", "Content-Type": "application/json"},
        )
        start = time.monotonic()
        try:
            with urlopen(request, timeout=10) as response:
                status = response.status
        except URLError as error:
            status = getattr(error, "code", "network_error")
        except TimeoutError:
            status = "timeout"
        return {**event, "status": status, "latencyMs": round((time.monotonic() - start) * 1000)}

    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        for result in pool.map(send, range(args.count)):
            print(json.dumps(result))


if __name__ == "__main__":
    main()
