#!/usr/bin/env bash
# Local unit test for relay.py with a fake Ollama upstream (no model needed).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'kill "$FAKE" "$RELAY" 2>/dev/null || true; rm -rf "$TMP"' EXIT

cat > "$TMP/fake_ollama.py" <<'PY'
import json, http.server, sys
class H(http.server.BaseHTTPRequestHandler):
    protocol_version = "HTTP/1.1"
    def log_message(self, *a): pass
    def do_GET(self):
        b = json.dumps({"models": [{"name": "qwen3:4b", "model": "qwen3:4b"}]}).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(b))); self.end_headers(); self.wfile.write(b)
    def do_POST(self):
        n = int(self.headers.get("Content-Length") or 0); req = json.loads(self.rfile.read(n) or b"{}")
        if req.get("stream"):
            self.send_response(200); self.send_header("Content-Type", "text/event-stream")
            self.send_header("Transfer-Encoding", "chunked"); self.end_headers()
            for piece in (b'data: {"choices":[{"delta":{"content":"4"}}]}\n\n', b"data: [DONE]\n\n"):
                self.wfile.write(b"%x\r\n%s\r\n" % (len(piece), piece))
            self.wfile.write(b"0\r\n\r\n"); self.wfile.flush(); return
        out = json.dumps({"id": "x", "object": "chat.completion",
                          "choices": [{"index": 0, "message": {"role": "assistant", "content": "4"}}],
                          "echo_think": req.get("think")}).encode()
        self.send_response(200); self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(out))); self.end_headers(); self.wfile.write(out)
http.server.ThreadingHTTPServer(("127.0.0.1", int(sys.argv[1])), H).serve_forever()
PY
python3 "$TMP/fake_ollama.py" 18080 & FAKE=$!
RELAY_KEY=test-key RELAY_PORT=18787 OLLAMA_URL=http://127.0.0.1:18080 THINK=false \
  python3 "$ROOT/qwen-vm/relay.py" >"$TMP/relay.log" 2>&1 & RELAY=$!
for i in $(seq 1 30); do curl -fsS http://127.0.0.1:18787/health >/dev/null 2>&1 && break; sleep 0.3; done

fail() { echo "FAIL: $*" >&2; cat "$TMP/relay.log" >&2; exit 1; }
[ "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:18787/v1/models)" = 401 ] || fail "no-auth should be 401"
[ "$(curl -s -o /dev/null -w '%{http_code}' -H 'Authorization: Bearer nope' http://127.0.0.1:18787/v1/models)" = 401 ] || fail "bad key should be 401"
curl -fsS -H 'Authorization: Bearer test-key' http://127.0.0.1:18787/v1/models | grep -q 'qwen3:4b' || fail "models list"
curl -fsS -H 'Authorization: Bearer test-key' -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","messages":[{"role":"user","content":"2+2?"}]}' \
  http://127.0.0.1:18787/v1/chat/completions | grep -q '"content": "4"' || fail "chat completion"
curl -fsS -H 'Authorization: Bearer test-key' -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","messages":[{"role":"user","content":"2+2?"}]}' \
  http://127.0.0.1:18787/v1/chat/completions | grep -q '"echo_think": false' || fail "think default false"
curl -sN -H 'Authorization: Bearer test-key' -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","stream":true,"messages":[{"role":"user","content":"2+2?"}]}' \
  http://127.0.0.1:18787/v1/chat/completions | grep -q '\[DONE\]' || fail "streaming"
[ "$(curl -s -o /dev/null -w '%{http_code}' -H 'Authorization: Bearer test-key' http://127.0.0.1:18787/etc/passwd)" = 404 ] || fail "unknown path 404"
echo "relay tests passed"
