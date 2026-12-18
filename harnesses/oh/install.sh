#!/usr/bin/env bash
# harness-gates oh install — link gates, the skill (into oh's skills dir) and oh-gates; oh's config is left untouched
# Usage: harnesses/oh/install.sh | harnesses/oh/install.sh --uninstall
# Rules reach oh through <cwd>/.claude/rules/harness-gates.md, which oh-gates places for the length of a run, because
# oh's own global channel (~/.openharness/local_rules/rules.md) is regenerated at session end and
# --append-system-prompt replaces oh's base prompt.
set -euo pipefail

ROOT=$(cd "$(dirname "$(readlink -f "$0")")/../.." && pwd)
OH_HOME=${OPENHARNESS_CONFIG_DIR:-$HOME/.openharness}
LOG="$HOME/.local/state/harness-gates/oh.log"

link() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then echo "ok      $2"; return; fi
  if [ -e "$2" ] || [ -L "$2" ]; then echo "SKIP    $2 exists and is not ours; left alone" >&2; return; fi
  mkdir -p "$(dirname "$2")"; ln -s "$1" "$2"; echo "linked  $2 -> $1"
}
unlink_ours() { # target linkpath
  if [ -L "$2" ] && [ "$(readlink -f "$2")" = "$(readlink -f "$1")" ]; then rm "$2"; echo "removed $2"; else echo "ok      $2 not ours or absent"; fi
}

if [ "${1:-}" = "--uninstall" ]; then
  unlink_ours "$ROOT/harnesses/oh/oh-gates" "$HOME/.local/bin/oh-gates"
  unlink_ours "$ROOT/skills/harness-gates" "$OH_HOME/skills/harness-gates"
  exit 0
fi

mkdir -p "$(dirname "$LOG")"
link "$ROOT/bin/gates" "$HOME/.local/bin/gates"
link "$ROOT/skills/harness-gates" "$OH_HOME/skills/harness-gates"
link "$ROOT/harnesses/oh/oh-gates" "$HOME/.local/bin/oh-gates"
