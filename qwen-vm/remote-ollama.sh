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
if [ ! -f "$RELAY_DIR/relay.py" ]; then
  # self-heal: fetch the relay from the public repo if the workflow step was skipped
  curl -fsSL "https://raw.githubusercontent.com/gggbro216-sketch/-/main/qwen-vm/relay.py" \
    -o "$RELAY_DIR/relay.py" || { echo "relay.py missing and download failed" >&2; exit 1; }
  [ -s "$RELAY_DIR/relay.env" ] || printf 'RELAY_KEY=%s\n' "$RELAY_KEY" > "$RELAY_DIR/relay.env"
  chmod 600 "$RELAY_DIR/relay.env"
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

# --- quick tunnel -> relay -------------------------------------------------
# Reuse an existing quick tunnel for this relay port if one is still alive,
# otherwise start a fresh one.
LIVE_URL="$(grep -hEo 'https://[a-z0-9-]+\.trycloudflare\.com' "$RELAY_DIR/cloudflared.log" 2>/dev/null | tail -1 || true)"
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
echo "RELAY_OK key=$RELAY_PORT model=$MODEL"
echo "Base URL: ${URL%/}/v1"
echo "Auth:     Authorization: Bearer <QWEN_API_KEY>"
