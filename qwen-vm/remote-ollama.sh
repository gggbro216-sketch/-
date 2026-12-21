#!/usr/bin/env bash
# Codespace/VM bootstrap: Ollama + qwen3:4b + qwen-relay (Bearer proxy on :8787)
# + cloudflared quick tunnel (temporary public URL) pointing to the relay.
#   bash qwen-vm/remote-ollama.sh
# Output includes:  RELAY_OK  and  Base URL: https://<...>.trycloudflare.com/v1
set -euo pipefail

MODEL="${MODEL:-qwen3:4b}"
THINK="${OLLAMA_THINK:-false}"
RELAY_PORT="${RELAY_PORT:-8787}"
RELAY_DIR="${RELAY_DIR:-$HOME/qwen-relay}"
mkdir -p "$RELAY_DIR"
RELAY_KEY="$(grep -m1 '^RELAY_KEY=' "$RELAY_DIR/relay.env" 2>/dev/null | cut -d= -f2- || true)"
[ -n "$RELAY_KEY" ] || RELAY_KEY="${RELAY_KEY_ENV:-change-me}"

# --- Ollama ---------------------------------------------------------------
if ! command -v ollama >/dev/null 2>&1; then
  curl -fsSL https://ollama.com/install.sh | sh
fi
if ! pgrep -f 'ollama serve' >/dev/null 2>&1; then
  OLLAMA_HOST=127.0.0.1:11434 setsid nohup ollama serve </dev/null >"$RELAY_DIR/ollama.log" 2>&1 &
fi
for i in $(seq 1 30); do
  curl -fsS http://127.0.0.1:11434/api/tags >/dev/null 2>&1 && break
  sleep 2
done

# --- model ----------------------------------------------------------------
if ! curl -fsS http://127.0.0.1:11434/api/tags | grep -q "\"name\":\"$MODEL\""; then
  curl -fsS -X POST http://127.0.0.1:11434/api/pull -H 'Content-Type: application/json' \
    -d "{\"name\":\"$MODEL\",\"stream\":false}" | tail -c 200; echo
fi
curl -fsS -X POST http://127.0.0.1:11434/api/generate -H 'Content-Type: application/json' \
  -d "{\"model\":\"$MODEL\",\"keep_alive\":\"2h\"}" >/dev/null 2>&1 || true

# --- relay ----------------------------------------------------------------
LIVE_URL="$(grep -hEo 'https://[a-z0-9-]+\.trycloudflare\.com' "$RELAY_DIR/cloudflared.log" 2>/dev/null | tail -1 || true)"
# relay.py is kept in sync with the repo (sha256 marker in relay.env). If the
# local copy is missing or outdated it is downloaded from the public repo, so
# a Codespace created by an older workflow still gets the fixed relay.
SRC="https://raw.githubusercontent.com/gggbro216-sketch/-/main/qwen-vm/relay.py"
if [ -n "${REPO_DIR:-}" ] && [ -f "$REPO_DIR/qwen-vm/relay.py" ]; then
  cp "$REPO_DIR/qwen-vm/relay.py" "$RELAY_DIR/relay.py.new"
else
  curl -fsSL "$SRC" -o "$RELAY_DIR/relay.py.new" || cp "$RELAY_DIR/relay.py" "$RELAY_DIR/relay.py.new" 2>/dev/null || true
fi
if [ -s "$RELAY_DIR/relay.py.new" ]; then
  OLD="$(sha256sum "$RELAY_DIR/relay.py" 2>/dev/null | cut -d' ' -f1 || true)"
  NEW="$(sha256sum "$RELAY_DIR/relay.py.new" | cut -d' ' -f1)"
  if [ "$OLD" != "$NEW" ]; then
    mv -f "$RELAY_DIR/relay.py.new" "$RELAY_DIR/relay.py"
    pkill -f '[r]elay.py' >/dev/null 2>&1 || true
    sleep 1
    echo "relay.py updated ($NEW)"
  else
    rm -f "$RELAY_DIR/relay.py.new"
  fi
  grep -q "^RELAY_SHA=$NEW$" "$RELAY_DIR/relay.env" 2>/dev/null || echo "RELAY_SHA=$NEW" >> "$RELAY_DIR/relay.env"
fi
if ! pgrep -f "relay.py" >/dev/null 2>&1; then
  (cd "$RELAY_DIR" && RELAY_KEY="$RELAY_KEY" RELAY_PORT="$RELAY_PORT" \
    OLLAMA_URL=http://127.0.0.1:11434 THINK="$THINK" \
    setsid nohup python3 relay.py </dev/null >"$RELAY_DIR/relay.log" 2>&1 &)
fi
for i in $(seq 1 20); do
  curl -fsS -H "Authorization: Bearer $RELAY_KEY" "http://127.0.0.1:$RELAY_PORT/v1/models" >/dev/null 2>&1 && break
  sleep 1
done
# start a fresh tunnel only when the running relay is not reachable through it
if [ -n "$LIVE_URL" ]; then
  H="$(curl -s -m 15 -o /dev/null -w '%{http_code}' -H "Authorization: Bearer $RELAY_KEY" "$LIVE_URL/v1/models" || true)"
  [ "$H" = "200" ] || LIVE_URL=""
fi

# --- quick tunnel -> relay -------------------------------------------------
# Reuse an existing quick tunnel for this relay port if one is still alive,
# otherwise start a fresh one.
if [ -n "$LIVE_URL" ] && pgrep -f "cloudflared tunnel --url http://127.0.0.1:$RELAY_PORT" >/dev/null 2>&1; then
  URL="$LIVE_URL"
else
  pkill -f 'cloudflared tunnel --url' >/dev/null 2>&1 || true
  [ -x /tmp/cloudflared ] || curl -fsSL -o /tmp/cloudflared \
    https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64
  chmod +x /tmp/cloudflared
  : > "$RELAY_DIR/cloudflared.log"
  setsid nohup /tmp/cloudflared tunnel --url "http://127.0.0.1:$RELAY_PORT" --no-autoupdate \
    </dev/null >"$RELAY_DIR/cloudflared.log" 2>&1 &
  URL=""
  for i in $(seq 1 30); do
    URL=$(grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' "$RELAY_DIR/cloudflared.log" 2>/dev/null | tail -1 || true)
    [ -n "$URL" ] && break
    sleep 2
  done
fi

curl -fsS --max-time 15 -H "Authorization: Bearer $RELAY_KEY" "http://127.0.0.1:$RELAY_PORT/health" >/dev/null 2>&1 \
  && echo "HEALTH_OK" || echo "HEALTH_FAIL"
echo "RELAY_OK key=$RELAY_PORT model=$MODEL sha=$(sha256sum "$RELAY_DIR/relay.py" 2>/dev/null | cut -c1-12 || true)"
echo "Base URL: ${URL%/}/v1"
echo "Auth:     Authorization: Bearer <QWEN_API_KEY>"
