#!/usr/bin/env python3
"""OpenAI-compatible proxy for Ollama, protected with a Bearer key.

Runs inside the Codespace (127.0.0.1:8787).  Public access goes through a
cloudflared tunnel.  Routes: /v1/models, /v1/chat/completions (streaming and
non-streaming), /api/tags, /health.  Everything else -> 404.

auth: Authorization: Bearer $RELAY_KEY (also accepts x-api-key).
"""
import json
import os
import sys
import threading
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

OLLAMA = os.environ.get("OLLAMA_URL", "http://127.0.0.1:11434").rstrip("/")
KEY = os.environ.get("RELAY_KEY", "")
PORT = int(os.environ.get("RELAY_PORT", "8787"))
THINK = os.environ.get("THINK", "false").lower() == "true"
ALLOWED = ("/v1/models", "/v1/chat/completions", "/api/tags", "/health")


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.0"          # one request per connection: 100% deterministic
    # across cloudflared/python's differing body/keep-alive handling

    def log_message(self, *a):
        sys.stderr.write("[relay] " + (a[0] % a[1:]) + "\n")

    # ---- helpers ---------------------------------------------------------
    def _send(self, code, body=b"", ctype="application/json", extra=()):
        self.send_response(code)
        self.send_header("Content-Type", ctype)
        self.send_header("Access-Control-Allow-Origin", "*")
        for k, v in extra:
            self.send_header(k, v)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        if self.command != "HEAD" and body:
            self.wfile.write(body)

    def _json(self, code, obj):
        self._send(code, json.dumps(obj, ensure_ascii=False).encode())

    def _auth(self):
        h = (self.headers.get("Authorization") or "").strip()
        key = self.headers.get("x-api-key") or ""
        ok = (h in (f"Bearer {KEY}", f"bearer {KEY}")) or (key == KEY)
        if KEY and ok:
            return True
        self._json(401, {"error": {"message": "unauthorized", "type": "invalid_request_error",
                                   "code": "invalid_api_key"}})
        return False

    def _read_body(self):
        te = (self.headers.get("Transfer-Encoding") or "").lower()
        if "chunked" in te:
            parts = []
            while True:
                line = self.rfile.readline(65536).strip()
                if not line:
                    break
                try:
                    size = int(line.split(b";")[0], 16)
                except ValueError:
                    break
                if size == 0:
                    # consume trailer / final CRLF
                    while True:
                        t = self.rfile.readline(65536)
                        if t in (b"\r\n", b"\n", b""):
                            break
                    break
                parts.append(self.rfile.read(size))
                self.rfile.read(2)  # trailing CRLF
            return b"".join(parts)
        n = int(self.headers.get("Content-Length") or 0)
        return self.rfile.read(n) if n > 0 else b""

    # ---- HTTP verbs ------------------------------------------------------
    def handle_one_request(self):
        # HTTP/1.1 keep-alive safety: even when an error is raised or a handler
        # returns early, the request body must not stay in the socket, otherwise
        # the next request on this connection is parsed from the leftovers.
        try:
            super().handle_one_request()
        finally:
            try:
                if getattr(self, "rfile", None) is not None and self.close_connection is False:
                    self._drain_pending()
            except Exception:  # noqa: BLE001
                self.close_connection = True

    def _drain_pending(self):
        try:
            n = int(self.headers.get("Content-Length") or 0)
        except (TypeError, ValueError):
            n = 0
        if n <= 0:
            return
        remain = n
        while remain > 0:
            data = self.rfile.read(min(remain, 65536))
            if not data:
                break
            remain -= len(data)

    def do_OPTIONS(self):
        self._send(204, b"", "text/plain", (
            ("Access-Control-Allow-Headers", "authorization, content-type, x-api-key"),
            ("Access-Control-Allow-Methods", "GET, POST, OPTIONS")))

    def do_GET(self):
        try:
            self._read_body()               # drain any unexpected body
        except Exception:  # noqa: BLE001
            self.close_connection = True
        path = self.path.split("?", 1)[0]
        if path == "/health":
            return self._json(200, {"ok": True})
        if not self._auth():
            return
        if path == "/v1/models":
            try:
                with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=30) as r:
                    data = json.load(r)
                models = [{"id": m["name"], "object": "model",
                           "created": 0, "owned_by": "ollama",
                           "name": m["name"]} for m in data.get("models", [])]
                return self._json(200, {"object": "list", "data": models})
            except Exception as e:  # noqa: BLE001
                return self._json(502, {"error": {"message": str(e)}})
        if path == "/api/tags":
            try:
                with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=30) as r:
                    return self._json(200, json.load(r))
            except Exception as e:  # noqa: BLE001
                return self._json(502, {"error": {"message": str(e)}})
        return self._json(404, {"error": {"message": "not found"}})

    def do_POST(self):
        path = self.path.split("?", 1)[0]
        try:
            raw = self._read_body()             # ALWAYS drain the body first
        except Exception:  # noqa: BLE001
            self.close_connection = True
            return self._json(400, {"error": {"message": "bad body"}})
        if not self._auth():
            return
        if path not in ("/v1/chat/completions", "/api/chat"):
            return self._json(404, {"error": {"message": "not found"}})
        try:
            payload = json.loads(raw or b"{}")
        except Exception:  # noqa: BLE001
            return self._json(400, {"error": {"message": "invalid json"}})
        if not isinstance(payload, dict) or "model" not in payload or not payload.get("messages"):
            return self._json(400, {"error": {"message": "'model' and 'messages' are required"}})
        if "think" not in payload and "chat_template_kwargs" not in payload:
            payload["think"] = THINK
        stream = bool(payload.get("stream"))
        target = OLLAMA + ("/v1/chat/completions" if path == "/v1/chat/completions" else "/api/chat")
        req = urllib.request.Request(
            target, data=json.dumps(payload).encode(),
            headers={"Content-Type": "application/json"}, method="POST")
        try:
            resp = urllib.request.urlopen(req, timeout=600)
        except urllib.error.HTTPError as e:
            msg = e.read().decode(errors="replace")
            try:
                msg = json.loads(msg).get("error", {}).get("message", msg)
            except Exception:  # noqa: BLE001
                pass
            return self._json(e.code, {"error": {"message": msg}})
        except Exception as e:  # noqa: BLE001
            return self._json(502, {"error": {"message": str(e)}})

        with resp:
            if not stream:
                body = resp.read()
                return self._send(resp.status, body, "application/json")
            # Streaming: relay chunk by chunk, then finish the response cleanly.
            ctype = resp.headers.get("Content-Type", "text/event-stream")
            self.send_response(resp.status)
            self.send_header("Content-Type", ctype)
            self.send_header("Cache-Control", "no-cache")
            self.send_header("Access-Control-Allow-Origin", "*")
            self.send_header("Transfer-Encoding", "chunked")
            self.end_headers()
            try:
                while True:
                    chunk = resp.read1(2048) if hasattr(resp, "read1") else resp.read(2048)
                    if not chunk:
                        break
                    self.wfile.write(b"%x\r\n%s\r\n" % (len(chunk), chunk))
                    self.wfile.flush()
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
            except (BrokenPipeError, ConnectionResetError):
                self.close_connection = True
            return

    def do_HEAD(self):
        self._json(200, {"ok": True})


class Server(ThreadingHTTPServer):
    daemon_threads = True      # close the connection after each response: proxies
    allow_reuse_address = True # (cloudflared) re-frame bodies, keep-alive only adds risk
    request_queue_size = 64


def main():
    srv = Server(("127.0.0.1", PORT), Handler)
    print(f"[relay] listening on 127.0.0.1:{PORT} -> {OLLAMA}", flush=True)
    srv.serve_forever()


if __name__ == "__main__":
    main()
