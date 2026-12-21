#!/usr/bin/env bash
# Pull every model listed in QWEN_MODELS from the running Ollama service.
set -euo pipefail
MODEL="${QWEN_MODEL:-qwen3:4b}"
BASE="http://${QWEN_LISTEN:-127.0.0.1}:${QWEN_PORT:-11434}"

if ! curl -fsS "$BASE/api/tags" >/dev/null 2>&1; then
  echo "Ollama is not answering at $BASE" >&2
  exit 1
fi

for m in ${QWEN_MODELS:-$MODEL}; do
  echo "Pulling $m ..."
  curl -fsS -X POST "$BASE/api/pull" -H 'Content-Type: application/json' \
    -d "{\"name\":\"$m\",\"stream\":false}" | head -c 400; echo
done
curl -fsS "$BASE/api/tags" | head -c 800; echo
