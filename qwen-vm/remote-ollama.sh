#!/usr/bin/env bash
# One-shot installer for a plain Ubuntu/Debian VM: Ollama + qwen3:4b +
# cloudflared quick tunnel (public OpenAI-compatible URL, no key).
#   curl -fsSL https://raw.githubusercontent.com/gggbro216-sketch/-/main/qwen-vm/remote-ollama.sh | sudo bash
set -euo pipefail

MODEL="${MODEL:-qwen3:4b}"
# Fast answers on a 2-vCPU Codespace: disable Qwen3 "thinking" unless asked.
THINK="${OLLAMA_THINK:-false}"
if ! command -v ollama >/dev/null 2>&1; then
  curl -fsSL https://ollama.com/install.sh | sh
fi
if ! pgrep -f 'ollama serve' >/dev/null 2>&1; then
  OLLAMA_HOST=0.0.0.0:11434 nohup ollama serve >/tmp/ollama.log 2>&1 &
fi
for i in $(seq 1 30); do curl -fsS http://127.0.0.1:11434/api/tags >/dev/null 2>&1 && break; sleep 2; done
curl -fsS http://127.0.0.1:11434/api/tags | grep -q "\"name\":\"$MODEL\"" || \
  curl -fsS -X POST http://127.0.0.1:11434/api/pull -H 'Content-Type: application/json' \
    -d "{\"name\":\"$MODEL\",\"stream\":false}" | tail -c 300; echo

if ! pgrep -f 'cloudflared tunnel' >/dev/null 2>&1; then
  [ -x /tmp/cloudflared ] || curl -fsSL -o /tmp/cloudflared \
    https://github.com/cloudflare/cloudflared/releases/latest/download/cloudflared-linux-amd64
  chmod +x /tmp/cloudflared
  nohup /tmp/cloudflared tunnel --url http://127.0.0.1:11434 --no-autoupdate >/tmp/cloudflared.log 2>&1 &
fi
for i in $(seq 1 30); do
  URL=$(grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' /tmp/cloudflared.log | tail -1 || true)
  [ -n "$URL" ] && break
  sleep 2
done
echo
echo "Base URL: ${URL%/}/v1"
echo "Model:    $MODEL"
echo
echo "think:    $THINK"
echo
curl -fsS --max-time 300 -X POST "${URL%/}/v1/chat/completions" -H 'Content-Type: application/json' \
  -d "{\"model\":\"$MODEL\",\"think\":$THINK,\"stream\":false,\"messages\":[{\"role\":\"user\",\"content\":\"2+2? Answer with one number.\"}]}" | head -c 300; echo
