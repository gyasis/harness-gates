#!/usr/bin/env bash
# harness-gates goose install — link gates, the skill and goose-gates, and add the rules block to ~/.config/goose/.goosehints
# Usage: harnesses/goose/install.sh | harnesses/goose/install.sh --uninstall
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
HINTS=${GOOSE_HINTS:-$HOME/.config/goose/.goosehints}
BEGIN="# harness-gates:begin (managed by harness-gates/harnesses/goose/install.sh)"
END="# harness-gates:end"

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}

strip_block() { # file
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
p.write_text("".join(out))
PY
}

if [ "${1:-}" = "--uninstall" ]; then
  if [ -f "$HINTS" ] && grep -qF "$BEGIN" "$HINTS"; then
    cp "$HINTS" "$HINTS.bak-harness-gates-$(date +%F)"
    strip_block "$HINTS"; echo "removed rules block from $HINTS"
  else
    echo "ok      $HINTS has no harness-gates block"
  fi
  exit 0
fi

link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
link "$ROOT/skills/harness-gates" "$HOME/.agents/skills/harness-gates"
link "$ROOT/harnesses/goose/goose-gates" "$HOME/.local/bin/goose-gates"

mkdir -p "$(dirname "$HINTS")"
if [ -f "$HINTS" ]; then
  cp "$HINTS" "$HINTS.bak-harness-gates-$(date +%F)"
  grep -qF "$BEGIN" "$HINTS" && strip_block "$HINTS"
fi
{ [ -s "$HINTS" ] && echo; printf '%s\n' "$BEGIN"; cat "$ROOT/core/rules.md"; printf '%s\n' "$END"; } >> "$HINTS"
echo "wrote rules block to $HINTS"
