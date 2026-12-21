#!/usr/bin/env bash
# Validates the Qwen Codespace workflow and its scripts.
# Runs in .github/workflows/qwen-check.yml (GitHub runner: PyYAML is installed).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WF="$ROOT/.github/workflows/qwen.yml"

python3 - "$WF" <<'PY'
import sys, yaml
d = yaml.safe_load(open(sys.argv[1]))
steps = d["jobs"]["qwen"]["steps"]
names = [s.get("name", s.get("uses", "")) for s in steps]
assert any("codespaces" in (s.get("run") or "") for s in steps), "no Codespaces API step"
assert any("gh codespace ssh" in (s.get("run") or "") for s in steps), "no gh codespace ssh step"
assert any("remote-ollama.sh" in (s.get("run") or "") for s in steps), "no remote-ollama.sh step"
assert any("trycloudflare" in (s.get("run") or "") for s in steps), "no tunnel URL publication"
print("workflow YAML ok:", ", ".join(names))
PY

for f in "$ROOT"/qwen-vm/*.sh "$ROOT"/qwen-vm/githooks/qwen-commit-msg; do
  bash -n "$f" && echo "ok  $f"
done
grep -q 'qwen3:4b' "$ROOT/qwen-vm/remote-ollama.sh" && echo "ok  model tag in remote-ollama.sh"
grep -q 'cloudflared' "$ROOT/qwen-vm/remote-ollama.sh" && echo "ok  cloudflared in remote-ollama.sh"
echo "selfcheck passed"
