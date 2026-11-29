#!/usr/bin/env bash
# harness-gates pi/omp install — mount harness-gates.ts, link the skill, add one pointer line to AGENTS.md
# Usage: harnesses/pi/install.sh [--uninstall]     (pi)
#        harnesses/omp/install.sh [--uninstall]    (omp; the folder name picks the harness)
set -euo pipefail

HERE=$(cd "$(dirname "$0")" && pwd)             # not resolved: pi/ or omp/
H=$(basename "$HERE")
ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
EXT="$ROOT/harnesses/pi/harness-gates.ts"
case "$H" in pi) AGENT=$HOME/.pi/agent ;; omp) AGENT=$HOME/.omp/agent ;; *) echo "run from harnesses/pi or harnesses/omp" >&2; exit 2 ;; esac
AGENTS_MD=$HOME/.pi/agent/AGENTS.md              # shared by pi and omp (omp's is a symlink to it)
BEGIN="<!-- harness-gates:begin -->"
END="<!-- harness-gates:end -->"
LINE="Working rules: run \`gates rules\` and follow them; log problems with \`gates findings add\`; run \`gates check\` before saying done (harness-gates)."

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}
unlink_ours() {
  if [ -L "$1" ] && [ "$(readlink -f "$1")" = "$(readlink -f "$2")" ]; then rm "$1"; echo "removed $1"; else echo "ok      $1 not ours or absent"; fi
}
other_mounted() { # is the other harness's extension still linked?
  local o=$HOME/.pi/agent/extensions/harness-gates.ts
  [ "$H" = pi ] && o=$HOME/.omp/agent/extensions/harness-gates.ts
  [ -L "$o" ]
}

if [ "${1:-}" = "--uninstall" ]; then
  unlink_ours "$AGENT/extensions/harness-gates.ts" "$EXT"
  unlink_ours "$AGENT/skills/harness-gates" "$ROOT/skills/harness-gates"
  if other_mounted; then echo "ok      AGENTS.md pointer kept (the other harness still uses it)"
  elif grep -qF "$BEGIN" "$AGENTS_MD" 2>/dev/null; then
    cp "$AGENTS_MD" "$AGENTS_MD.bak-harness-gates-$(date +%F)"
    python3 - "$AGENTS_MD" "$BEGIN" "$END" <<'PY'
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
p.write_text("".join(out))
PY
    echo "removed AGENTS.md pointer"
  fi
  exit 0
fi

link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
link "$ROOT/skills/harness-gates" "$AGENT/skills/harness-gates"
link "$EXT" "$AGENT/extensions/harness-gates.ts"
if grep -qF "$BEGIN" "$AGENTS_MD" 2>/dev/null; then
  echo "ok      $AGENTS_MD already has the pointer"
else
  cp "$AGENTS_MD" "$AGENTS_MD.bak-harness-gates-$(date +%F)"
  printf '\n%s\n%s\n%s\n' "$BEGIN" "$LINE" "$END" >> "$AGENTS_MD"
  echo "added pointer to $AGENTS_MD (backup $AGENTS_MD.bak-harness-gates-$(date +%F))"
fi
