#!/usr/bin/env python3
"""
Mock SIEM receiver for lab 02-2.

Endpoints:
  GET  /health  - health check
  GET  /events  - last accepted events
  POST /events  - accept JSON payload and append it to an NDJSON file
"""

from __future__ import annotations

import argparse
import json
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from typing import Any
from urllib.parse import urlparse


class SiemState:
    def __init__(self, output: Path, keep: int) -> None:
        self.output = output
        self.keep = keep
        self.events: list[dict[str, Any]] = []
        self.output.parent.mkdir(parents=True, exist_ok=True)

    def append(self, source: str, payload: Any, headers: dict[str, str]) -> dict[str, Any]:
        event = {
            "received_at": datetime.now(timezone.utc).isoformat(),
            "source": source,
            "headers": headers,
            "payload": payload,
        }
        self.events.append(event)
        self.events = self.events[-self.keep :]
        with self.output.open("a", encoding="utf-8") as fh:
            fh.write(json.dumps(event, ensure_ascii=False, sort_keys=True) + "\n")
        return event


class SiemHandler(BaseHTTPRequestHandler):
    server_version = "MockSIEM/1.0"

    def _send_json(self, status: int, payload: Any) -> None:
        body = json.dumps(payload, ensure_ascii=False, indent=2).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self) -> None:  # noqa: N802
        path = urlparse(self.path).path
        if path == "/health":
            self._send_json(200, {"status": "ok", "service": "mock-siem"})
            return
        if path == "/events":
            state: SiemState = self.server.state  # type: ignore[attr-defined]
            self._send_json(200, {"count": len(state.events), "events": state.events})
            return
        self._send_json(404, {"error": "not_found", "path": path})

    def do_POST(self) -> None:  # noqa: N802
        path = urlparse(self.path).path
        if path != "/events":
            self._send_json(404, {"error": "not_found", "path": path})
            return

        size = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(size)
        try:
            payload = json.loads(raw.decode("utf-8")) if raw else {}
        except json.JSONDecodeError as exc:
            self._send_json(400, {"error": "invalid_json", "message": str(exc)})
            return

        state: SiemState = self.server.state  # type: ignore[attr-defined]
        headers = {key: value for key, value in self.headers.items()}
        event = state.append(self.client_address[0], payload, headers)
        print(json.dumps(event, ensure_ascii=False, sort_keys=True), flush=True)
        self._send_json(202, {"status": "accepted", "output": str(state.output)})

    def log_message(self, fmt: str, *args: Any) -> None:
        print(f"{self.client_address[0]} - {fmt % args}", flush=True)


def parse_args() -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="Mock SIEM HTTP receiver")
    parser.add_argument("--host", default="0.0.0.0", help="Bind address")
    parser.add_argument("--port", type=int, default=8088, help="Bind port")
    parser.add_argument(
        "--output",
        default="/var/tmp/mock_siem_events.ndjson",
        help="Output NDJSON file",
    )
    parser.add_argument("--keep", type=int, default=50, help="Events kept in memory")
    return parser.parse_args()


def main() -> None:
    args = parse_args()
    server = ThreadingHTTPServer((args.host, args.port), SiemHandler)
    server.state = SiemState(Path(args.output), args.keep)  # type: ignore[attr-defined]
    print(f"Mock SIEM listening on http://{args.host}:{args.port}", flush=True)
    print(f"Writing accepted events to {args.output}", flush=True)
    server.serve_forever()


if __name__ == "__main__":
    main()
