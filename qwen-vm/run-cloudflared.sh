#!/usr/bin/env bash
# Runs cloudflared with the named-tunnel token (ingress configured in Cloudflare).
set -euo pipefail
DIR="$HOME/qwen-relay"
TOKEN="$(cat "$DIR/tunnel.token")"
if ! command -v cloudflared >/dev/null 2>&1; then
  [ -x /usr/local/bin/cloudflared ] || curl -fsSL -o /tmp/cloudflared \
    https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64
  chmod +x /tmp/cloudflared
  sudo mv /tmp/cloudflared /usr/local/bin/cloudflared 2>/dev/null || cp /tmp/cloudflared "$DIR/cloudflared"
fi
BIN="$(command -v cloudflared || echo "$DIR/cloudflared")"
pkill -f 'cloudflared tunnel run' >/dev/null 2>&1 || true
setsid nohup "$BIN" tunnel run --token "$TOKEN" </dev/null >"$DIR/cloudflared.log" 2>&1 &
sleep 3
tail -5 "$DIR/cloudflared.log" || true
