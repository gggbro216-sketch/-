#!/usr/bin/env bash
# One command to bring the Qwen Codespace endpoint back after it slept.
#   GH_PAT=ghp_... bash qwen-vm/wake.sh [codespace]
# Needs: gh CLI, secret GH_PAT (classic PAT, scope codespace).
set -euo pipefail
REPO="${REPO:-gggbro216-sketch/-}"
CS="${1:-}"
GH_TOKEN="${GH_PAT:?GH_PAT (classic PAT with codespace scope) is required}"
export GH_TOKEN
if [ -z "$CS" ]; then
  CS="$(gh api /user/codespaces --jq '.codespaces[0].name' 2>/dev/null || true)"
fi
[ -n "$CS" ] || { echo "no Codespace found"; exit 1; }
echo "waking $CS ..."
gh api -X POST "https://api.github.com/user/codespaces/$CS/start" >/dev/null || true
for i in $(seq 1 40); do
  S="$(gh api "https://api.github.com/user/codespaces/$CS" --jq '.state' 2>/dev/null || echo ?)"
  echo "[$i] $S"; [ "$S" = "Available" ] && break; sleep 10
done
KEY="$(gh secret list -R "$REPO" 2>/dev/null | awk '$1=="QWEN_API_KEY"{print "set"}' || true)"
echo "QWEN_API_KEY secret: ${KEY:-missing}"
if [ "${KEY:-missing}" = "missing" ]; then
  echo "QWEN_API_KEY secret is missing; run the workflow Qwen 4B Codespace to install the relay."; exit 0
fi
gh codespace ssh -c "$CS" -- "bash -s" <<'REMOTE' || true
set -euo pipefail
curl -fsS -m 10 http://127.0.0.1:11434/api/tags >/dev/null 2>&1 || {
  OLLAMA_HOST=127.0.0.1:11434 setsid nohup ollama serve </dev/null >"$HOME/qwen-relay/ollama.log" 2>&1 &
  sleep 5
}
if curl -fsS http://127.0.0.1:8787/health >/dev/null 2>&1; then echo "relay already running"; else
  echo "relay not running; start workflow Qwen 4B Codespace"; exit 1
fi
echo "quick tunnel URL:"
grep -Eo 'https://[a-z0-9-]+\.trycloudflare\.com' "$HOME/qwen-relay/cloudflared.log" 2>/dev/null | tail -1 || true
REMOTE
