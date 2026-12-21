#!/usr/bin/env bash
# Local tests for relay.py with a fake Ollama upstream (no model needed).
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
            pieces = [b'data: {"choices":[{"delta":{"content":"4"}}]}\n\n', b"data: [DONE]\n\n"]
            body = b"".join(pieces)
            self.send_response(200); self.send_header("Content-Type", "text/event-stream")
            self.send_header("Content-Length", str(len(body))); self.end_headers(); self.wfile.write(body); return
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
for i in $(seq 1 50); do curl -fsS http://127.0.0.1:18787/health >/dev/null 2>&1 && break; sleep 0.2; done
fail() { echo "FAIL: $*" >&2; cat "$TMP/relay.log" >&2; exit 1; }

[ "$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:18787/v1/models)" = 401 ] || fail "no-auth 401"
[ "$(curl -s -o /dev/null -w '%{http_code}' -H 'Authorization: Bearer nope' http://127.0.0.1:18787/v1/models)" = 401 ] || fail "bad key 401"
curl -fsS -H 'Authorization: Bearer test-key' http://127.0.0.1:18787/v1/models | grep -q 'qwen3:4b' || fail "models"
curl -fsS -H 'Authorization: Bearer test-key' -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","messages":[{"role":"user","content":"2+2?"}]}' \
  http://127.0.0.1:18787/v1/chat/completions | grep -q '"content": "4"' || fail "chat"
OUT=$(curl -fsS -H 'Authorization: Bearer test-key' -H 'Content-Type: application/json' \
  -d '{"model":"qwen3:4b","messages":[{"role":"user","content":"2+2?"}]}' \
  http://127.0.0.1:18787/v1/chat/completions)
echo "$OUT" | grep -q '"echo_think": false' || fail "think default false"
echo "$OUT" | grep -q '"object": "chat.completion"' || fail "openai shape"

# 1) keep-alive: several requests over ONE connection, including 401s with bodies
python3 - "$TMP" <<'PY' || exit 1
import http.client, json, sys
c = http.client.HTTPConnection("127.0.0.1", 18787, timeout=10)
def post(path, obj, key="test-key"):
    body = json.dumps(obj).encode()
    h = {"Content-Type": "application/json"}
    if key: h["Authorization"] = "Bearer " + key
    c.request("POST", path, body=body, headers=h)
    r = c.getresponse(); return r.status, r.read()
st, _ = post("/v1/chat/completions", {"model": "qwen3:4b", "messages": [{"role": "user", "content": "a"}]}, key=None)
assert st == 401, f"first 401 got {st}"
st, _ = post("/v1/chat/completions", {"model": "qwen3:4b", "messages": [{"role": "user", "content": "b"}]}, key="wrong")
assert st == 401, f"second 401 got {st}"
for i in range(5):
    st, b = post("/v1/chat/completions", {"model": "qwen3:4b", "messages": [{"role": "user", "content": f"q{i}"}]})
    assert st == 200 and json.loads(b)["choices"][0]["message"]["content"] == "4", (st, b[:200])
# bad JSON, then a good request on the same connection
c.request("POST", "/v1/chat/completions", body=b"{not json",
          headers={"Authorization": "Bearer test-key", "Content-Type": "application/json"})
r = c.getresponse(); r.read(); assert r.status == 400, r.status
st, _ = post("/v1/chat/completions", {"model": "qwen3:4b", "messages": [{"role": "user", "content": "again"}]})
assert st == 200, st
c.close()
print("keep-alive ok")
PY

# 2) chunked request body (proxy re-framing the POST)
python3 - "$TMP" <<'PY' || exit 1
import socket, sys
body = b'{"model":"qwen3:4b","messages":[{"role":"user","content":"chunked"}]}'
s = socket.create_connection(("127.0.0.1", 18787), timeout=10)
req = (b"POST /v1/chat/completions HTTP/1.1\r\nHost: x\r\nAuthorization: Bearer test-key\r\n"
       b"Content-Type: application/json\r\nTransfer-Encoding: chunked\r\n\r\n" +
       b"%x\r\n%s\r\n0\r\n\r\n" % (len(body), body))
s.sendall(req)
data = b""
while b"\r\n\r\n" not in data:
    data += s.recv(4096)
head, rest = data.split(b"\r\n\r\n", 1)
assert b" 200 " in head.split(b"\r\n")[0], head.split(b"\r\n")[0]
s.close()
print("chunked body ok")
PY

# 3) streaming is proper chunked HTTP and terminates
python3 - "$TMP" <<'PY' || exit 1
import http.client, json
c = http.client.HTTPConnection("127.0.0.1", 18787, timeout=20)
c.request("POST", "/v1/chat/completions",
          body=json.dumps({"model": "qwen3:4b", "stream": True,
                           "messages": [{"role": "user", "content": "s"}]}),
          headers={"Authorization": "Bearer test-key", "Content-Type": "application/json"})
r = c.getresponse(); data = r.read()
assert r.status == 200, r.status
assert b"data: [DONE]" in data and b'"content":"4"' in data, data[:200]
c.close()
print("stream ok")
PY

[ "$(curl -s -o /dev/null -w '%{http_code}' -H 'Authorization: Bearer test-key' http://127.0.0.1:18787/etc/passwd)" = 404 ] || fail "unknown path 404"
echo "relay tests passed"
