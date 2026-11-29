#!/usr/bin/env bash
# harness-gates dsh install — link the gates CLI and skill, and mount dsh-gates.mjs in dsh profiles
# Usage: harnesses/dsh/install.sh [profile ...]   (default: headless web dsh-tui)
#        harnesses/dsh/install.sh --uninstall [profile ...]
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
PLUGIN="$ROOT/harnesses/dsh/dsh-gates.mjs"
DSH_HOME=${DSH_HOME:-$HOME/.dsh}
BEGIN="# harness-gates:begin (managed by harness-gates/harnesses/dsh/install.sh)"
END="# harness-gates:end"

uninstall=0
if [ "${1:-}" = "--uninstall" ]; then uninstall=1; shift; fi
profiles=("$@")
[ ${#profiles[@]} -eq 0 ] && profiles=(headless web dsh-tui)

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}

if [ $uninstall -eq 0 ]; then
  link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
  link "$ROOT/skills/harness-gates" "$HOME/.agents/skills/harness-gates"
fi

for p in "${profiles[@]}"; do
  patch="$DSH_HOME/profiles/$p/cordis.patch.yml"
  if [ ! -f "$patch" ]; then echo "skip    profile $p: no $patch" >&2; continue; fi
  has=0; grep -qF "$BEGIN" "$patch" && has=1
  if [ $uninstall -eq 1 ]; then
    [ $has -eq 0 ] && { echo "ok      profile $p has no harness-gates row"; continue; }
    cp "$patch" "$patch.bak-harness-gates-$(date +%F)"
    python3 - "$patch" "$BEGIN" "$END" <<'PY'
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
    echo "removed profile $p"
    continue
  fi
  [ $has -eq 1 ] && { echo "ok      profile $p already mounts harness-gates"; continue; }
  cp "$patch" "$patch.bak-harness-gates-$(date +%F)"
  printf '%s\n- insert:\n    - id: harness-gates\n      name: %s\n%s\n' "$BEGIN" "'$PLUGIN'" "$END" >> "$patch"
  echo "mounted profile $p (backup $patch.bak-harness-gates-$(date +%F))"
done
