#!/usr/bin/env bash
# harness-gates kimi install — link gates + skill, add a rules pointer block to ~/.agents/AGENTS.md,
# and add the Stop / UserPromptSubmit [[hooks]] to ~/.kimi-code/config.toml (backup first)
# Usage: harnesses/kimi/install.sh [--uninstall]
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
HOOK="$ROOT/harnesses/kimi/kimi-gates.py"
CONFIG=${KIMI_CONFIG:-$HOME/.kimi-code/config.toml}
AGENTS=${KIMI_AGENTS_MD:-$HOME/.agents/AGENTS.md}
BEGIN="# harness-gates:begin (managed by harness-gates/harnesses/kimi/install.sh)"
END="# harness-gates:end"
MBEGIN="<!-- harness-gates:begin (managed by harness-gates/harnesses/kimi/install.sh) -->"
MEND="<!-- harness-gates:end -->"
STAMP=$(date +%F)

uninstall=0
[ "${1:-}" = "--uninstall" ] && uninstall=1

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}

# strip_block FILE BEGIN END — remove the marked block (inclusive), in place
strip_block() {
  python3 - "$1" "$2" "$3" <<'PY'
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
p.write_text("".join(out).rstrip("\n") + "\n" if "".join(out).strip() else "")
PY
}

backup() { cp "$1" "$1.bak-harness-gates-$STAMP"; echo "backup  $1.bak-harness-gates-$STAMP"; }

if [ $uninstall -eq 0 ]; then
  link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
  link "$ROOT/skills/harness-gates" "$HOME/.agents/skills/harness-gates"
fi

# --- rules: marked block in AGENTS.md (kimi reads ~/.agents/AGENTS.md at every prompt assembly) ---
if [ $uninstall -eq 1 ]; then
  if [ -f "$AGENTS" ] && grep -qF "$MBEGIN" "$AGENTS"; then
    backup "$AGENTS"; strip_block "$AGENTS" "$MBEGIN" "$MEND"
    [ -s "$AGENTS" ] || { rm -f "$AGENTS"; echo "removed $AGENTS (was only our block; backup kept)"; }
    echo "removed rules block from $AGENTS"
  else echo "ok      no rules block in $AGENTS"; fi
else
  mkdir -p "$(dirname "$AGENTS")"
  if [ -f "$AGENTS" ]; then backup "$AGENTS"; grep -qF "$MBEGIN" "$AGENTS" && strip_block "$AGENTS" "$MBEGIN" "$MEND"; fi
  {
    [ -s "$AGENTS" ] && echo
    printf '%s\n' "$MBEGIN"
    printf '%s\n' "## Working rules (harness-gates)"
    printf '%s\n' "Follow the rules printed by \`gates rules\` ($ROOT/core/rules.md); read them once per session."
    printf '%s\n' "For multi-step work keep \`gates goals\`; log problems with \`gates findings add\`; run \`gates check\` before saying done."
    printf '%s\n' "Shared CLI tools: \`gates toolbelt\`."
    printf '%s\n' "$MEND"
  } >> "$AGENTS"
  echo "wrote   rules pointer block to $AGENTS"
fi

# --- gate: [[hooks]] in config.toml ---
[ -f "$CONFIG" ] || { echo "SKIP    $CONFIG not found" >&2; exit 0; }
has=0; grep -qF "$BEGIN" "$CONFIG" && has=1
if [ $uninstall -eq 1 ]; then
  [ $has -eq 0 ] && { echo "ok      $CONFIG has no harness-gates hooks"; exit 0; }
  backup "$CONFIG"; strip_block "$CONFIG" "$BEGIN" "$END"; echo "removed hooks from $CONFIG"
  exit 0
fi
[ $has -eq 1 ] && { echo "ok      $CONFIG already has harness-gates hooks"; exit 0; }
backup "$CONFIG"
cat >> "$CONFIG" <<TOML

$BEGIN
[[hooks]]
event = "UserPromptSubmit"
command = "python3 '$HOOK' prompt"
timeout = 10

[[hooks]]
event = "Stop"
command = "python3 '$HOOK' stop"
timeout = 30
$END
TOML
echo "added   Stop + UserPromptSubmit hooks to $CONFIG"
