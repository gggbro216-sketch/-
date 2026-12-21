#!/usr/bin/env python3
"""Tiny OpenAI-compatible proxy for Ollama, protected with a Bearer key.

Listens on 127.0.0.1:8787 inside the Codespace.  The Cloudflare Worker in
cloudflare-worker/ proxies to it through a Cloudflare Tunnel (or a reverse
tunnel) so the public URL never changes.

Routes:
  GET  /v1/models
  POST /v1/chat/completions   (streaming and non-streaming; adds "think": false)
  GET  /api/tags
  GET  /health
Everything else -> 404.  Auth: Authorization: Bearer $RELAY_KEY.
"""
import json
import os
import sys
import urllib.error
import urllib.request
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

OLLAMA = os.environ.get("OLLAMA_URL", "http://127.0.0.1:11434").rstrip("/")
KEY = os.environ.get("RELAY_KEY", "")
PORT = int(os.environ.get("RELAY_PORT", "8787"))
THINK = os.environ.get("THINK", "false").lower() == "true"


class Handler(BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"

    def log_message(self, *a):
        sys.stderr.write("[relay] " + (a[0] % a[1:]) + "\n")

    def _auth(self):
        h = self.headers.get("Authorization", "")
        if h != f"Bearer {KEY}":
            self.send_response(401)
            self.send_header("Content-Type", "application/json")
            body = b'{"error":{"message":"unauthorized"}}'
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            return False
        return True

    def _json(self, code, obj):
        body = json.dumps(obj, ensure_ascii=False).encode()
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_OPTIONS(self):
        self.send_response(204)
        self.send_header("Access-Control-Allow-Origin", "*")
        self.send_header("Access-Control-Allow-Headers", "authorization, content-type")
        self.send_header("Access-Control-Allow-Methods", "GET, POST, OPTIONS")
        self.send_header("Content-Length", "0")
        self.end_headers()

    def do_GET(self):
        if self.path == "/health":
            return self._json(200, {"ok": True})
        if not self._auth():
            return
        if self.path == "/v1/models":
            try:
                with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=30) as r:
                    data = json.load(r)
                models = [{"id": m["name"], "object": "model", "owned_by": "ollama"}
                          for m in data.get("models", [])]
                return self._json(200, {"object": "list", "data": models})
            except Exception as e:  # noqa: BLE001
                return self._json(502, {"error": {"message": str(e)}})
        if self.path == "/api/tags":
            try:
                with urllib.request.urlopen(OLLAMA + "/api/tags", timeout=30) as r:
                    return self._json(200, json.load(r))
            except Exception as e:  # noqa: BLE001
                return self._json(502, {"error": {"message": str(e)}})
        self._json(404, {"error": {"message": "not found"}})

    def do_POST(self):
        if not self._auth():
            return
        if self.path not in ("/v1/chat/completions", "/api/chat"):
            return self._json(404, {"error": {"message": "not found"}})
        n = int(self.headers.get("Content-Length") or 0)
        raw = self.rfile.read(n) if n else b"{}"
        try:
            payload = json.loads(raw or b"{}")
        except Exception:  # noqa: BLE001
            return self._json(400, {"error": {"message": "invalid json"}})
        if "think" not in payload:
            payload["think"] = THINK
        stream = bool(payload.get("stream"))
        target = OLLAMA + ("/v1/chat/completions" if self.path == "/v1/chat/completions" else "/api/chat")
        req = urllib.request.Request(
            target, data=json.dumps(payload).encode(),
            headers={"Content-Type": "application/json"}, method="POST")
        try:
            resp = urllib.request.urlopen(req, timeout=600)
        except urllib.error.HTTPError as e:
            return self._json(e.code, {"error": {"message": e.read().decode(errors="replace")}})
        except Exception as e:  # noqa: BLE001
            return self._json(502, {"error": {"message": str(e)}})
        with resp:
            ctype = resp.headers.get("Content-Type", "application/json")
            self.send_response(resp.status)
            self.send_header("Content-Type", ctype)
            self.send_header("Access-Control-Allow-Origin", "*")
            if stream:
                self.send_header("Cache-Control", "no-cache")
                self.send_header("Transfer-Encoding", "chunked")
                self.end_headers()
                while True:
                    chunk = resp.read(1024)
                    if not chunk:
                        break
                    self.wfile.write(b"%x\r\n%s\r\n" % (len(chunk), chunk))
                    self.wfile.flush()
                self.wfile.write(b"0\r\n\r\n")
                self.wfile.flush()
            else:
                body = resp.read()
                self.send_header("Content-Length", str(len(body)))
                self.end_headers()
                self.wfile.write(body)


if __name__ == "__main__":
    ThreadingHTTPServer(("127.0.0.1", PORT), Handler).serve_forever()
