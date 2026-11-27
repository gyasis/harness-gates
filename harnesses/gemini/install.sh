#!/usr/bin/env bash
# harness-gates gemini install — link the gates CLI and skill, add the rules block to ~/.gemini/GEMINI.md,
# and register the AfterAgent gate hook in ~/.gemini/settings.json (existing keys kept)
# Usage: harnesses/gemini/install.sh [--uninstall]
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
HOOK="$ROOT/harnesses/gemini/gemini-gates.mjs"
GEM_HOME_DIR=${GEMINI_HOME_DIR:-$HOME/.gemini}
MD="$GEM_HOME_DIR/GEMINI.md"
SETTINGS="$GEM_HOME_DIR/settings.json"
BEGIN="<!-- harness-gates:begin (managed by harness-gates/harnesses/gemini/install.sh) -->"
END="<!-- harness-gates:end -->"
STAMP=$(date +%F)

uninstall=0
[ "${1:-}" = "--uninstall" ] && uninstall=1

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}

backup() { [ -e "$1" ] && [ ! -e "$1.bak-harness-gates-$STAMP" ] && cp -p "$1" "$1.bak-harness-gates-$STAMP" && echo "backup  $1.bak-harness-gates-$STAMP" || true; }

if [ $uninstall -eq 0 ]; then
  link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
  link "$ROOT/skills/harness-gates" "$HOME/.agents/skills/harness-gates"
fi

mkdir -p "$GEM_HOME_DIR"
[ -e "$MD" ] && backup "$MD"
backup "$SETTINGS"

python3 - "$MD" "$SETTINGS" "$BEGIN" "$END" "$HOOK" "$ROOT/core/rules.md" "$uninstall" <<'PY'
import json, sys
from pathlib import Path
md, settings, begin, end, hook, rules, un = Path(sys.argv[1]), Path(sys.argv[2]), sys.argv[3], sys.argv[4], sys.argv[5], sys.argv[6], sys.argv[7] == "1"
NAME = "harness-gates"

# GEMINI.md: marked block that imports the live rules file
text = md.read_text() if md.exists() else ""
lines, out, skip = text.splitlines(keepends=True), [], False
for line in lines:
    if line.rstrip("\n") == begin:
        skip = True
    if not skip:
        out.append(line)
    if skip and line.rstrip("\n") == end:
        skip = False
text = "".join(out)
if un:
    if md.exists():
        md.write_text(text)
    print("removed GEMINI.md block")
else:
    block = f"{begin}\n@{rules}\n{end}\n"
    md.write_text(text + ("" if not text or text.endswith("\n") else "\n") + block)
    print(f"wrote   GEMINI.md block importing {rules}")

# settings.json: hooks.AfterAgent entry named harness-gates
cfg = json.loads(settings.read_text()) if settings.exists() and settings.read_text().strip() else {}
groups = cfg.setdefault("hooks", {}).setdefault("AfterAgent", [])
groups[:] = [g for g in groups if not any(h.get("name") == NAME for h in g.get("hooks", []))]
if not un:
    groups.append({"hooks": [{"name": NAME, "type": "command", "command": f"node {hook}", "timeout": 10000,
                              "description": "harness-gates findings gate"}]})
if not groups:
    del cfg["hooks"]["AfterAgent"]
if not cfg["hooks"]:
    del cfg["hooks"]
settings.write_text(json.dumps(cfg, indent=2) + "\n")
print("removed" if un else "set    ", "AfterAgent hook in", settings)
PY
