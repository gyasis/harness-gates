#!/usr/bin/env python3
"""gates-hook — Codex hook for harness-gates: rules at SessionStart, findings gate at Stop.

SessionStart: prints hookSpecificOutput.additionalContext holding core/rules.md (full) or a pointer
(HARNESS_GATES_RULES=pointer). Stop: while <cwd>/.harness-gates/findings.json has open or blocked
findings, prints {"decision":"block","reason":...} so Codex continues the turn, at most MAX_NUDGES
times per turn, then lets the turn end. Failures are logged and swallowed (exit 0, no output).
Log: ~/.local/state/harness-gates/codex.log. Off switch: file ~/.local/state/harness-gates/codex-off.
"""
import json
import os
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent.parent
STATE = Path.home() / ".local/state/harness-gates"
LOG = STATE / "codex.log"
OFF = STATE / "codex-off"
COUNTS = STATE / "codex-nudges"
MAX_NUDGES = int(os.environ.get("HARNESS_GATES_MAX_NUDGES", "2"))
POINTER = (
    "## Working rules (harness-gates)\nRun `gates rules` and follow them. For multi-step work keep "
    "`gates goals`; log problems with `gates findings add`; run `gates check` before saying done. "
    "Shared CLI tools: `gates toolbelt`."
)


def log(msg):
    try:
        STATE.mkdir(parents=True, exist_ok=True)
        with LOG.open("a") as fh:
            fh.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S%z')} {msg}\n")
    except OSError:
        pass


def open_findings(cwd):
    f = Path(cwd) / os.environ.get("HARNESS_GATES_DIR", ".harness-gates") / "findings.json"
    if not f.exists():
        return []
    data = json.loads(f.read_text(encoding="utf-8"))
    return [x for x in data.get("findings", []) if x.get("status") in ("open", "blocked")]


def bump(key):
    COUNTS.mkdir(parents=True, exist_ok=True)
    old = sorted(COUNTS.iterdir(), key=lambda p: p.stat().st_mtime)
    for p in old[:-200]:
        p.unlink(missing_ok=True)
    p = COUNTS / key
    n = int(p.read_text()) if p.exists() else 0
    p.write_text(str(n + 1))
    return n


def session_start(ev):
    if OFF.exists():
        return
    rules = POINTER if os.environ.get("HARNESS_GATES_RULES") == "pointer" else (ROOT / "core/rules.md").read_text(encoding="utf-8").strip()
    print(json.dumps({"hookSpecificOutput": {"hookEventName": "SessionStart", "additionalContext": rules}}))
    log(f"rules=injected source={ev.get('source')} sid={ev.get('session_id')} chars={len(rules)}")


def stop(ev):
    if OFF.exists():
        return
    cwd = ev.get("cwd") or os.getcwd()
    open_ = open_findings(cwd)
    if not open_:
        return
    key = f"{ev.get('session_id')}-{ev.get('turn_id')}"
    n = bump(key)
    if n >= MAX_NUDGES:
        log(f"gate=released sid={ev.get('session_id')} open={len(open_)} nudges={n} cwd={cwd}")
        return
    lines = [f"- {f.get('id')} [{f.get('severity')}/{f.get('status')}] {f.get('title')}" for f in open_[:10]]
    reason = "\n".join(
        [f"harness-gates: the findings gate is not clean. {len(open_)} finding(s) are still open in {cwd}:"]
        + lines
        + [
            "Fixed and checked it: `gates findings resolve --id <ID> --evidence \"...\" --verify-evidence \"...\"`.",
            "The finding is wrong or does not apply: `gates findings reject --id <ID> --reason \"why\"`. Never mark it resolved.",
            "You cannot fix it now: `gates findings block --id <ID> --reason \"what blocks it\"`, and tell the user it remains open.",
            "Do not claim the work is done while findings are open or blocked.",
        ]
    )
    print(json.dumps({"decision": "block", "reason": reason}))
    log(f"gate=nudge sid={ev.get('session_id')} n={n + 1} open={len(open_)} cwd={cwd} stop_hook_active={ev.get('stop_hook_active')}")


def main():
    try:
        ev = json.load(sys.stdin)
        name = ev.get("hook_event_name")
        if name == "SessionStart":
            session_start(ev)
        elif name == "Stop":
            stop(ev)
        else:
            log(f"ignored event={name}")
    except Exception as e:  # never break the harness turn
        log(f"error={e!r}")


main()
