#!/usr/bin/env bash
# Creates a GitHub fine-grained PAT that can use GitHub Models (the "Репозиторий
# моделей" endpoint: https://models.github.ai/inference) — an OpenAI-compatible
# LLM API available from phones without any VM or Codespace.
#
#   GH_TOKEN_ADMIN=<ghp_ or gho_ with repo scope> bash qwen-vm/build-github-models-key.sh
#
# The fresh token is printed once.  Store it as the `GITHUB_PAT` secret of this
# repository (and of the repo whose Actions you want to use it in):
#   gh secret set GITHUB_PAT -R gggbro216-sketch/-
set -euo pipefail

ADMIN="${GH_TOKEN_ADMIN:-$(gh auth token 2>/dev/null || true)}"
[ -n "$ADMIN" ] || { echo "No admin GitHub token (GH_TOKEN_ADMIN or gh auth)"; exit 1; }
API="https://api.github.com"
H=(-H "Authorization: Bearer $ADMIN" -H "X-GitHub-Api-Version: 2022-11-28" -H "Accept: application/vnd.github+json")

# Classic PATs cannot create fine-grained tokens; a fine-grained admin PAT can.
BODY=$(python3 - <<'PY'
import json
print(json.dumps({
  "name": "qwen-vm-github-models",
  "description": "LLM API from GitHub Models (qwen3:4b) for the phone",
  "expires_in_days": 90,
  "permissions": {
    "models": {"read": True},
    "contents": {"read": True},
    "actions": {"read": True, "write": True},
  },
}))
PY
)

RESP="$(curl -fsS -X POST "$API/user/fine-grained-tokens" "${H[@]}" -d "$BODY")"
TOKEN="$(printf '%s' "$RESP" | python3 -c 'import json,sys; print(json.load(sys.stdin)["token"])')"
echo "$TOKEN"
echo >&2
echo "Created fine-grained PAT (90 дней) с правом Models: read." >&2
echo "Проверка:" >&2
echo "  curl -s https://models.github.ai/inference/chat/completions \\" >&2
echo "       -H 'Authorization: Bearer <token>' -H 'Content-Type: application/json' \\" >&2
echo "       -d '{\"model\":\"openai/gpt-4o-mini\",\"messages\":[{\"role\":\"user\",\"content\":\"2+2?\"}]}'" >&2
echo "Сохраните: gh secret set GITHUB_PAT -R gggbro216-sketch/-" >&2
