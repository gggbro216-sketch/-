#!/usr/bin/env bash
# Smoke-test the Qwen endpoint.
#   QWEN_BASE=http://127.0.0.1:8080/v1 QWEN_API_KEY=... bash qwen-vm/test-call.sh "Вопрос"
set -euo pipefail
BASE="${QWEN_BASE:-http://127.0.0.1:8080/v1}"
KEY="${QWEN_API_KEY:-}"
MODEL="${QWEN_MODEL:-qwen3:4b}"
PROMPT="${1:-Кратко: что такое Qwen?}"

AUTH=()
[ -n "$KEY" ] && AUTH=(-H "Authorization: Bearer $KEY")

echo "--- GET /models"
curl -fsS "${AUTH[@]}" "$BASE/models"; echo
echo "--- POST /chat/completions"
curl -fsS "${AUTH[@]}" "$BASE/chat/completions" \
  -H 'Content-Type: application/json' \
  -d "{\"model\":\"$MODEL\",\"messages\":[{\"role\":\"user\",\"content\":\"$PROMPT\"}],\"stream\":false,\"options\":{\"num_ctx\":4096}}" \
  | head -c 2000; echo
