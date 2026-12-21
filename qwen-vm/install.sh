#!/usr/bin/env bash
# Deploy a persistent Qwen (Ollama) HTTP endpoint on a real VM.
#
#   sudo QWEN_REPO_DIR=/opt/qwen-vm bash /opt/qwen-vm/qwen-vm/install.sh
#
# Installs Ollama, downloads the model(s), creates a systemd unit and a
# small nginx reverse proxy that enforces the Bearer API key.
set -euo pipefail

REPO_DIR="${QWEN_REPO_DIR:-$(cd "$(dirname "$0")/.." && pwd)}"
CONF="$REPO_DIR/qwen-vm/config.env"
[ -f "$CONF" ] && . "$CONF"

QWEN_MODEL="${QWEN_MODEL:-qwen3:4b}"
QWEN_MODELS="${QWEN_MODELS:-$QWEN_MODEL}"
QWEN_LISTEN="${QWEN_LISTEN:-127.0.0.1}"
QWEN_PORT="${QWEN_PORT:-11434}"
QWEN_API_KEY="${QWEN_API_KEY:-}"
QWEN_USER="${QWEN_USER:-qwen}"
QWEN_GROUP="${QWEN_GROUP:-qwen}"
NGINX_PORT="${NGINX_PORT:-8080}"
OLLAMA_BIN="${OLLAMA_BIN:-/usr/local/bin/ollama}"

log() { printf '\033[1;36m[qwen-vm]\033[0m %s\n' "$*"; }
die() { printf '\033[1;31m[qwen-vm] %s\033[0m\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "Run as root (sudo)."
command -v systemctl >/dev/null 2>&1 || die "systemd is required."

log "Installing prerequisites"
if command -v apt-get >/dev/null 2>&1; then
  apt-get update -qq
  apt-get install -y -qq curl ca-certificates nginx openssl >/dev/null
elif command -v dnf >/dev/null 2>&1; then
  dnf install -y -q curl ca-certificates nginx openssl >/dev/null
fi

log "Installing Ollama"
if ! command -v "$OLLAMA_BIN" >/dev/null 2>&1 && ! command -v ollama >/dev/null 2>&1; then
  curl -fsSL https://ollama.com/install.sh | sh
fi
OLLAMA_BIN="$(command -v "$OLLAMA_BIN" 2>/dev/null || command -v ollama)"
log "Ollama at $OLLAMA_BIN ($("$OLLAMA_BIN" --version | head -1))"

id -u "$QWEN_USER" >/dev/null 2>&1 || useradd --system --home-dir /var/lib/qwen --shell /usr/sbin/nologin "$QWEN_USER"
groupadd -f --system "$QWEN_GROUP" 2>/dev/null || true
mkdir -p /var/lib/qwen/.ollama
chown -R "$QWEN_USER:$QWEN_GROUP" /var/lib/qwen

log "Writing systemd unit"
cat > /etc/systemd/system/qwen-ollama.service <<UNIT
[Unit]
Description=Ollama (Qwen) HTTP endpoint
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
User=$QWEN_USER
Group=$QWEN_GROUP
Environment=OLLAMA_HOST=$QWEN_LISTEN:$QWEN_PORT
Environment=OLLAMA_HOME=/var/lib/qwen/.ollama
Environment=OLLAMA_KEEP_ALIVE=30m
Environment=OLLAMA_MAX_LOADED_MODELS=2
ExecStart=$OLLAMA_BIN serve
Restart=always
RestartSec=5
LimitNOFILE=65536

[Install]
WantedBy=multi-user.target
UNIT
systemctl daemon-reload
systemctl enable --now qwen-ollama.service

log "Waiting for Ollama on $QWEN_LISTEN:$QWEN_PORT"
for _ in $(seq 1 60); do
  curl -fsS "http://$QWEN_LISTEN:$QWEN_PORT/api/tags" >/dev/null 2>&1 && break
  sleep 2
done
curl -fsS "http://$QWEN_LISTEN:$QWEN_PORT/api/tags" >/dev/null || die "Ollama did not start"

log "Pull models: $QWEN_MODELS"
for m in $QWEN_MODELS; do
  curl -fsS -X POST "http://$QWEN_LISTEN:$QWEN_PORT/api/pull" \
    -H 'Content-Type: application/json' -d "{\"name\":\"$m\",\"stream\":false}" | head -c 300; echo
done

log "Configuring nginx reverse proxy (port $NGINX_PORT, Bearer auth)"
if [ -z "$QWEN_API_KEY" ]; then
  QWEN_API_KEY="$(openssl rand -hex 24)"
  log "Generated QWEN_API_KEY — add it to $CONF and to clients:"
  echo "QWEN_API_KEY=$QWEN_API_KEY"
fi
cat > /etc/nginx/conf.d/qwen.conf <<NGINX
server {
    listen $NGINX_PORT;
    server_name _;

    location / {
        if (\$http_authorization != "Bearer $QWEN_API_KEY") { return 401; }
        proxy_pass http://$QWEN_LISTEN:$QWEN_PORT;
        proxy_http_version 1.1;
        proxy_set_header Host \$host;
        proxy_set_header X-Real-IP \$remote_addr;
        proxy_set_header X-Forwarded-For \$proxy_add_x_forwarded_for;
        proxy_buffering off;
        proxy_read_timeout 600s;
        client_max_body_size 32m;
    }
}
NGINX
nginx -t
systemctl enable --now nginx
systemctl reload nginx || systemctl restart nginx

log "Done."
echo
echo "OpenAI-compatible endpoint: http://<VM_IP>:$NGINX_PORT/v1/chat/completions"
echo "Model: $QWEN_MODEL"
echo "Auth:  Authorization: Bearer <QWEN_API_KEY from $CONF>"
echo
echo "Smoke test:"
echo "  curl -s http://127.0.0.1:$NGINX_PORT/v1/models -H 'Authorization: Bearer <KEY>'"
echo "  curl -s http://127.0.0.1:$NGINX_PORT/v1/chat/completions -H 'Authorization: Bearer <KEY>' \\"
echo "       -H 'Content-Type: application/json' -d '{\"model\":\"$QWEN_MODEL\",\"messages\":[{\"role\":\"user\",\"content\":\"Привет\"}]}'"
