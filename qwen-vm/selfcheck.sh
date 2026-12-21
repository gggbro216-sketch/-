#!/usr/bin/env bash
# Validates the Qwen workflows (Codespace quick + stable URL) and scripts.
# Runs in .github/workflows/qwen-check.yml (PyYAML is installed on the runner).
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"

python3 - "$ROOT" <<'PY'
import sys, pathlib, yaml

root = pathlib.Path(sys.argv[1])
wf1 = yaml.safe_load((root / ".github/workflows/qwen.yml").read_text())
steps1 = wf1["jobs"]["qwen"]["steps"]
runs1 = "\n".join(s.get("run") or "" for s in steps1)
assert "gh codespace ssh" in runs1, "qwen.yml: no gh codespace ssh"
assert "qwen-vm/relay.py" in runs1, "qwen.yml: relay is not uploaded"
assert "qwen-vm/remote-ollama.sh" in runs1, "qwen.yml: remote-ollama.sh is not run"
assert "trycloudflare" in runs1, "qwen.yml: no quick tunnel URL handling"
assert "QWEN_TUNNEL_URL" in runs1, "qwen.yml: tunnel URL is not published"
print("qwen.yml ok:", len(steps1), "steps")

wf2 = yaml.safe_load((root / ".github/workflows/qwen-stable-url.yml").read_text())
steps2 = wf2["jobs"]["stable"]["steps"]
runs2 = "\n".join(s.get("run") or "" for s in steps2)
for needle in ("cfd_tunnel", "cp -r cloudflare-worker", "wrangler deploy", "TUNNEL_URL", "--var \"QWEN_API_KEY"):
    assert needle in runs2, f"qwen-stable-url.yml: missing {needle}"
assert "cfargotunnel.com" in runs2, "qwen-stable-url.yml: tunnel url not built"
print("qwen-stable-url.yml ok:", len(steps2), "steps")
PY

for f in "$ROOT"/qwen-vm/*.sh "$ROOT"/qwen-vm/githooks/qwen-commit-msg; do
  bash -n "$f" && echo "ok  $f"
done
python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read())" "$ROOT/qwen-vm/relay.py" && echo "ok  relay.py"
grep -q 'RELAY_OK' "$ROOT/qwen-vm/remote-ollama.sh" && echo "ok  RELAY_OK marker"
grep -q 'qwen3:4b' "$ROOT/qwen-vm/remote-ollama.sh" && echo "ok  model tag"
if command -v node >/dev/null 2>&1; then
  node --check "$ROOT/cloudflare-worker/worker.js" && echo "ok  worker.js"
fi
bash "$ROOT/qwen-vm/test-relay.sh"
echo "selfcheck passed"
