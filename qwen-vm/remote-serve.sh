#!/usr/bin/env bash
# Persistent model server for the Codespace: Ollama + qwen3:4b + qwen-relay.
#   ollama:11434  <-- local only (no public port)
#   qwen-relay:8787 <-- tiny stable-key proxy (only /v1/... and /api/tags)
# The stable public URL is served by Cloudflare Worker (cloudflare-worker/worker.js).
set -euo pipefail

MODEL="${MODEL:-qwen3:4b}"
RELAY_PORT="${RELAY_PORT:-8787}"
RELAY_KEY="${RELAY_KEY:-}"
RELAY_DIR="${RELAY_DIR:-$HOME/qwen-relay}"
THINK="${OLLAMA_THINK:-false}"

# --- Ollama ---------------------------------------------------------------
if ! command -v ollama >/dev/null 2>&1; then
  curl -fsSL https://ollama.com/install.sh | sh
fi
if ! pgrep -f 'ollama serve' >/dev/null 2>&1; then
  OLLAMA_HOST=127.0.0.1:11434 nohup ollama serve >"$RELAY_DIR/ollama.log" 2>&1 &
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
# keep model loaded in RAM while the relay is up
curl -fsS -X POST http://127.0.0.1:11434/api/generate -H 'Content-Type: application/json' \
  -d "{\"model\":\"$MODEL\",\"keep_alive\":\"2h\"}" >/dev/null 2>&1 || true

# --- relay ----------------------------------------------------------------
mkdir -p "$RELAY_DIR"
if [ ! -f "$RELAY_DIR/relay.py" ] || [ ! -f "$RELAY_DIR/relay.env" ]; then
  echo "relay not installed (run the workflow, or create $RELAY_DIR/relay.py + relay.env)" >&2
  exit 1
fi
if ! pgrep -f "relay.py" >/dev/null 2>&1; then
  (cd "$RELAY_DIR" && RELAY_KEY="$RELAY_KEY" RELAY_PORT="$RELAY_PORT" \
    OLLAMA_URL=http://127.0.0.1:11434 RELAY_DIR="$RELAY_DIR" THINK="$THINK" \
    nohup python3 relay.py >"$RELAY_DIR/relay.log" 2>&1 &)
fi
for i in $(seq 1 20); do
  KEY="$(grep -m1 '^RELAY_KEY=' "$RELAY_DIR/relay.env" 2>/dev/null | cut -d= -f2- || true)"
  curl -fsS -H "Authorization: Bearer ${KEY:-$RELAY_KEY}" "http://127.0.0.1:$RELAY_PORT/v1/models" >/dev/null 2>&1 && break
  sleep 1
done
echo "RELAY_OK key=$RELAY_PORT model=$MODEL"
