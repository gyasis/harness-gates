#!/usr/bin/env bash
# harness-gates opencode install — link the gates CLI, skill and plugin; add the AGENTS.md pointer block
# Usage: harnesses/opencode/install.sh
#        harnesses/opencode/install.sh --uninstall
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
PLUGIN="$ROOT/harnesses/opencode/harness-gates.mjs"
OC_HOME=${OPENCODE_CONFIG_DIR:-$HOME/.config/opencode}
AGENTS="$OC_HOME/AGENTS.md"
PLUGIN_LINK="$OC_HOME/plugins/harness-gates.js"
BEGIN="<!-- harness-gates:begin (managed by harness-gates/harnesses/opencode/install.sh) -->"
END="<!-- harness-gates:end -->"

uninstall=0
[ "${1:-}" = "--uninstall" ] && uninstall=1

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}

unlink_ours() {
  if [ -L "$1" ] && [ "$(readlink -f "$1")" = "$(readlink -f "$2")" ]; then rm "$1"; echo "removed $1"; fi
}

strip_block() { # file: remove the marked block in place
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

has_block() { [ -f "$AGENTS" ] && grep -qF "$BEGIN" "$AGENTS"; }

if [ $uninstall -eq 1 ]; then
  unlink_ours "$PLUGIN_LINK" "$PLUGIN"
  if has_block; then
    cp "$AGENTS" "$AGENTS.bak-harness-gates-$(date +%F)"
    strip_block "$AGENTS"
    echo "removed AGENTS.md block (backup $AGENTS.bak-harness-gates-$(date +%F))"
  else
    echo "ok      AGENTS.md has no harness-gates block"
  fi
  exit 0
fi

link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
link "$ROOT/skills/harness-gates" "$HOME/.agents/skills/harness-gates"
link "$PLUGIN" "$PLUGIN_LINK"

if has_block; then
  echo "ok      AGENTS.md already has the harness-gates block"
else
  mkdir -p "$OC_HOME"
  if [ -f "$AGENTS" ]; then cp "$AGENTS" "$AGENTS.bak-harness-gates-$(date +%F)"; echo "backup  $AGENTS.bak-harness-gates-$(date +%F)"; fi
  {
    printf '%s\n' "$BEGIN"
    printf '%s\n' "## Working rules (harness-gates)" \
      "Run \`gates rules\` and follow them. For multi-step work keep \`gates goals\`; log problems with \`gates findings add\`;" \
      "run \`gates check\` before saying done. Shared CLI tools: \`gates toolbelt\`. The harness-gates plugin also adds these rules" \
      "to the system prompt and sends you back while findings are open."
    printf '%s\n' "$END"
  } >> "$AGENTS"
  echo "added   AGENTS.md block"
fi
