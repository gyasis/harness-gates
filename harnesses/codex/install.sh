#!/usr/bin/env bash
# harness-gates codex install — link the gates CLI and skill, and add SessionStart + Stop hooks to ~/.codex/hooks.json
# Usage: harnesses/codex/install.sh            (install)
#        harnesses/codex/install.sh --uninstall
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
HOOK="$ROOT/harnesses/codex/gates-hook.py"
CODEX_HOME=${CODEX_HOME:-$HOME/.codex}
FILE="$CODEX_HOME/hooks.json"
MARK="harness-gates"

uninstall=0
[ "${1:-}" = "--uninstall" ] && uninstall=1

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}

if [ $uninstall -eq 0 ]; then
  link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
  link "$ROOT/skills/harness-gates" "$HOME/.agents/skills/harness-gates"
fi

mkdir -p "$CODEX_HOME"
[ -f "$FILE" ] || echo '{"hooks":{}}' > "$FILE"
[ -e "$FILE.bak-harness-gates-$(date +%F)" ] || cp "$FILE" "$FILE.bak-harness-gates-$(date +%F)"
CFG="$CODEX_HOME/config.toml"
[ ! -f "$CFG" ] || [ -e "$CFG.bak-harness-gates-$(date +%F)" ] || cp "$CFG" "$CFG.bak-harness-gates-$(date +%F)"

python3 - "$FILE" "$HOOK" "$MARK" "$uninstall" <<'PY'
import json, sys
path, hook, mark, uninstall = sys.argv[1], sys.argv[2], sys.argv[3], sys.argv[4] == "1"
data = json.load(open(path))
hooks = data.setdefault("hooks", {})
ours = lambda g: any(mark in (h.get("statusMessage", "") + h.get("command", "")) for h in g.get("hooks", []))
for ev in ("SessionStart", "Stop"):
    groups = [g for g in hooks.get(ev, []) if not ours(g)]
    if not uninstall:
        groups.append({"hooks": [{"type": "command", "command": f"python3 '{hook}'", "timeout": 15, "statusMessage": mark}]})
    if groups:
        hooks[ev] = groups
    else:
        hooks.pop(ev, None)
json.dump(data, open(path, "w"), indent=2)
open(path, "a").write("\n")
print(("removed harness-gates hooks from " if uninstall else "installed harness-gates hooks in ") + path)
PY
# codex runs a user hook only when config.toml holds its current hash
if [ $uninstall -eq 0 ]; then python3 "$ROOT/harnesses/codex/trust.py" trust; else python3 "$ROOT/harnesses/codex/trust.py" untrust; fi
