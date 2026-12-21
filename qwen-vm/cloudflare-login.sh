#!/usr/bin/env bash
# One-time Cloudflare setup for the stable Qwen URL.
#
#   bash qwen-vm/cloudflare-login.sh
#
# Opens a browser page where you log in and pick the domain (zone) that will
# serve https://<zone>/qwen/v1/chat/completions.  The resulting API token is
# stored as the repository secret CF_API_TOKEN and the zone id as CF_ZONE_ID.
set -euo pipefail

REPO="${REPO:-gggbro216-sketch/-}"
CF_DIR="${CF_DIR:-$HOME/.config/qwen-cf}"
mkdir -p "$CF_DIR"
chmod 700 "$CF_DIR"

# tiny OAuth server: listens on 127.0.0.1:8976 and prints one URL
cat > "$CF_DIR/oauth.py" <<'PY'
import http.server, json, os, secrets, urllib.parse, urllib.request, sys

CLIENT_ID = "54d11594-84e4-41aa-b438-e81b8fa78ee7"
REDIRECT = "http://127.0.0.1:8976"

state = secrets.token_urlsafe(16)
print("OPEN THIS URL IN A BROWSER:")
print("  https://dash.cloudflare.com/oauth2/auth?" + urllib.parse.urlencode({
    "client_id": CLIENT_ID, "response_type": "code", "redirect_uri": REDIRECT,
    "scope": "offline_access", "state": state,
}))
sys.stdout.flush()

class H(http.server.BaseHTTPRequestHandler):
    def log_message(self, *a): pass
    def do_GET(self):
        q = urllib.parse.parse_qs(urllib.parse.urlparse(self.path).query)
        if q.get("state", [""])[0] != state:
            self.send_response(400); self.end_headers(); return
        code = q.get("code", [""])[0]
        with open(os.environ["CF_DIR"] + "/code", "w") as f:
            f.write(code)
        self.send_response(200)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.end_headers()
        self.wfile.write(b"<h3>Cloudflare login complete. You can close this tab.</h3>")

http.server.HTTPServer(("127.0.0.1", 8976), H).handle_request()
PY
rm -f "$CF_DIR/code"
CF_DIR="$CF_DIR" python3 "$CF_DIR/oauth.py" &
OAUTH_PID=$!
echo "Waiting for the browser login (Ctrl+C to cancel)..."
for i in $(seq 1 300); do
  [ -s "$CF_DIR/code" ] && break
  sleep 1
done
[ -s "$CF_DIR/code" ] || { kill "$OAUTH_PID" 2>/dev/null || true; echo "No code; aborted."; exit 1; }
kill "$OAUTH_PID" 2>/dev/null || true

CODE="$(cat "$CF_DIR/code")"
# Exchange the code: wrangler's token endpoint variant (works for dashboard OAuth)
RESP="$(curl -fsS -X POST https://dash.cloudflare.com/oauth2/token \
  -H 'Content-Type: application/json' \
  -d "{\"grant_type\":\"authorization_code\",\"client_id\":\"54d11594-84e4-41aa-b438-e81b8fa78ee7\",\"code\":\"$CODE\",\"redirect_uri\":\"http://127.0.0.1:8976\"}" )"
TOKEN="$(printf '%s' "$RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin).get("access_token",""))')"
[ -n "$TOKEN" ] || { echo "Token exchange failed: $RESP"; exit 1; }

ZONE_ID="$(curl -fsS "https://api.cloudflare.com/client/v4/zones?per_page=50" \
  -H "Authorization: Bearer $TOKEN" | python3 -c '
import json, sys
d = json.load(sys.stdin)
zs = [z for z in d.get("result", []) if z.get("status") == "active"]
print("\n".join(f"{z[\"id\"]} {z[\"name\"]}" for z in zs))
')"
[ -n "$ZONE_ID" ] || { echo "No active zone in the account (add a domain to Cloudflare first)."; exit 1; }
echo "Zones:"; echo "$ZONE_ID"
ZID="$(printf '%s\n' "$ZONE_ID" | head -1 | cut -d' ' -f1)"
NAME="$(printf '%s\n' "$ZONE_ID" | head -1 | cut -d' ' -f2)"
echo "$TOKEN" > "$CF_DIR/token"
echo "$ZID" > "$CF_DIR/zone_id"
echo "$NAME" > "$CF_DIR/zone_name"
chmod 600 "$CF_DIR/token"
echo
echo "Zone: $NAME ($ZID)"
echo "Storing secrets in $REPO ..."
gh secret set CF_API_TOKEN -R "$REPO" < "$CF_DIR/token"
gh secret set CF_ZONE_ID -R "$REPO" --body "$ZID"
echo "Done. Now run workflow: Qwen 4B stable URL"
