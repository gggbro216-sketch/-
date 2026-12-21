#!/usr/bin/env bash
# Validates the Qwen Codespace workflow and its embedded remote script.
# Runs in the standard "Qwen 4B on Codespace" workflow on a GitHub runner:
#   python3 -c 'import yaml' && pip install -q pyyaml
#   bash qwen-vm/selfcheck.sh
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
WF="$ROOT/.github/workflows/qwen.yml"

python3 - "$WF" <<'PY'
import sys, yaml
d = yaml.safe_load(open(sys.argv[1]))
wf = d["jobs"]["qwen"]
steps = wf["steps"]
assert any(s.get("uses", "").startswith("actions/checkout") for s in steps), "no checkout step"
inst = [s for s in steps if "Codespace" in s.get("name", "") and "Install" in s.get("name", "")]
assert inst, "no install step"
run = inst[0]["run"]
assert "ollama.com/install.sh" in run, "no ollama install"
assert "qwen3:4b" in run, "no qwen model"
assert "cloudflared" in run and "trycloudflare" in run, "no tunnel"
assert "QWEN_URL" in run, "no URL publication"
print("workflow YAML ok:", ", ".join(s.get("name", s.get("uses", "")) for s in steps))
PY

# Extract the remote heredoc and syntax-check it as a standalone bash script.
python3 - "$WF" "$ROOT" <<'PY'
import re, sys, pathlib, subprocess
src = pathlib.Path(sys.argv[1]).read_text()
m = re.search(r"<<'REMOTE'\n(.*?)\n\s*REMOTE\n", src, re.S)
assert m, "no REMOTE heredoc"
raw = m.group(1).splitlines()
pad = min((len(l) - len(l.lstrip(" ")) for l in raw if l.strip()), default=0)
body = "\n".join(l[pad:] if l.strip() else "" for l in raw) + "\n"
out = pathlib.Path(sys.argv[2]) / "qwen-vm" / "remote-check.sh"
out.write_text(body)
r = subprocess.run(["bash", "-n", str(out)], capture_output=True, text=True)
assert r.returncode == 0, r.stderr
print("remote script syntax ok:", out)
PY

# Local scripts
for f in "$ROOT"/qwen-vm/*.sh "$ROOT"/qwen-vm/githooks/qwen-commit-msg; do
  [ "$(basename "$f")" = "remote-check.sh" ] && continue
  bash -n "$f" && echo "ok  $f"
done
echo "selfcheck passed"
