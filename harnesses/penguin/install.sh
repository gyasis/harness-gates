#!/usr/bin/env bash
# harness-gates penguin install — link the gates CLI and skill, add the rules block to AGENTS.md, install the stop hook
# Usage: harnesses/penguin/install.sh [agent-id ...]   (default: default_agent)
#        harnesses/penguin/install.sh --uninstall [agent-id ...]
# Env:   PENGUIN_HOME (data root, default ~/.penguin/data), PENGUIN_PROJECT (default default_project)
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
HOOK_SRC="$ROOT/harnesses/penguin/hooks"
RULES="$ROOT/core/rules.md"
DATA=${PENGUIN_HOME:-$HOME/.penguin/data}
PROJECT=${PENGUIN_PROJECT:-default_project}
BEGIN="<!-- harness-gates:begin (managed by harness-gates/harnesses/penguin/install.sh) -->"
END="<!-- harness-gates:end -->"

uninstall=0
if [ "${1:-}" = "--uninstall" ]; then uninstall=1; shift; fi
agents=("$@")
[ ${#agents[@]} -eq 0 ] && agents=(default_agent)

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}

# strip_block FILE: remove the marked block from FILE in place
strip_block() {
  python3 - "$1" "$BEGIN" "$END" <<'PY'
import sys
from pathlib import Path
p, begin, end = Path(sys.argv[1]), sys.argv[2], sys.argv[3]
out, skip = [], False
for line in p.read_text().splitlines(keepends=True):
    if line.rstrip("\n") == begin:
        skip = True
    if not skip:
        out.append(line)
    if skip and line.rstrip("\n") == end:
        skip = False
p.write_text("".join(out).rstrip("\n") + ("\n" if out else ""))
PY
}

if [ $uninstall -eq 0 ]; then
  link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
fi

for a in "${agents[@]}"; do
  state="$DATA/projects/$PROJECT/agents/$a/agent_state"
  if [ ! -d "$state" ]; then echo "skip    agent $a: no $state" >&2; continue; fi
  agents_md="$state/AGENTS.md"
  hookdir="$state/hooks/harness-gates"
  skilllink="$state/skills/harness-gates"
  stamp=$(date +%F)

  if [ -f "$agents_md" ] && grep -qF "$BEGIN" "$agents_md"; then
    cp "$agents_md" "$agents_md.bak-harness-gates-$stamp"; strip_block "$agents_md"
  elif [ $uninstall -eq 0 ] && [ -f "$agents_md" ]; then
    cp "$agents_md" "$agents_md.bak-harness-gates-$stamp"
  fi

  if [ $uninstall -eq 1 ]; then
    rm -rf "$hookdir"
    if [ -L "$skilllink" ] && [ "$(readlink -f "$skilllink")" = "$(readlink -f "$ROOT/skills/harness-gates")" ]; then rm "$skilllink"; fi
    echo "removed agent $a: rules block, hook package, skill link"
    continue
  fi

  { [ -s "$agents_md" ] && printf '\n'; printf '%s\n' "$BEGIN"; cat "$RULES"; printf '\n%s\n' "$END"; } >> "$agents_md"
  rm -rf "$hookdir"; mkdir -p "$hookdir"
  cp "$HOOK_SRC/hooks.json" "$HOOK_SRC/stop.mjs" "$hookdir/"
  link "$ROOT/skills/harness-gates" "$skilllink"
  echo "agent $a: rules block in AGENTS.md, hook package $hookdir (AGENTS.md backup: $agents_md.bak-harness-gates-$stamp)"
done
