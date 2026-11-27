#!/usr/bin/env python3
"""kimi-gates — kimi hook for harness-gates: findings gate on Stop, nudge-counter reset on UserPromptSubmit.

Usage (from [[hooks]] in ~/.kimi-code/config.toml; the hook payload arrives as JSON on stdin):
  kimi-gates.py stop     exit 2 with the open-findings list on stderr while `gates check --json`
                         reports open or blocked findings; kimi then feeds stderr back as a user message.
                         At most MAX_NUDGES per turn, then it lets the turn end.
  kimi-gates.py prompt   resets the per-session nudge counter; prints nothing.

Errors are logged to ~/.local/state/harness-gates/kimi.log and swallowed (exit 0): a hook never breaks a turn.
Setting HARNESS_GATES_KIMI_OFF=1 disables the gate.
"""
import json
import os
import re
import subprocess
import sys
import time
from pathlib import Path

MAX_NUDGES = 2
STATE = Path.home() / ".local/state/harness-gates"
LOG = STATE / "kimi.log"
COUNTS = STATE / "kimi-nudges"


def log(msg):
    try:
        STATE.mkdir(parents=True, exist_ok=True)
        if LOG.exists() and LOG.stat().st_size > 1_000_000:
            LOG.replace(LOG.with_suffix(".log.1"))
        with LOG.open("a") as f:
            f.write(f"{time.strftime('%Y-%m-%dT%H:%M:%S%z')} {msg}\n")
    except Exception:
        pass


def counter(sid):
    return COUNTS / re.sub(r"[^A-Za-z0-9_.-]", "_", sid or "nosession")


def open_findings(cwd):
    out = subprocess.run(["gates", "check", "--json"], cwd=cwd, capture_output=True, text=True, timeout=20)
    data = json.loads(out.stdout)
    return data.get("open_findings", [])


def stop(payload, sid, cwd):
    if os.environ.get("HARNESS_GATES_KIMI_OFF") == "1":
        return 0
    open_ = open_findings(cwd)
    if not open_:
        log(f"gate=clean sid={sid} cwd={cwd}")
        return 0
    COUNTS.mkdir(parents=True, exist_ok=True)
    c = counter(sid)
    n = int(c.read_text() or 0) if c.exists() else 0
    if n >= MAX_NUDGES:
        log(f"gate=released sid={sid} open={len(open_)} nudges={n} cwd={cwd}")
        return 0
    c.write_text(str(n + 1))
    lines = [f"harness-gates: the findings gate is not clean. {len(open_)} finding(s) are still open in {cwd}:"]
    lines += [f"- {f.get('id')} [{f.get('severity')}/{f.get('status')}] {f.get('title')}" for f in open_[:10]]
    lines += [
        'Fixed and checked it: `gates findings resolve --id <ID> --evidence "…" --verify-evidence "…"`.',
        'The finding is wrong or does not apply: `gates findings reject --id <ID> --reason "why"`. Never mark it resolved.',
        'You cannot fix it now: `gates findings block --id <ID> --reason "what blocks it"`, and tell the user it remains open.',
        "Do not claim the work is done while findings are open or blocked.",
    ]
    sys.stderr.write("\n".join(lines) + "\n")
    log(f"gate=nudge sid={sid} n={n + 1} open={len(open_)} cwd={cwd}")
    return 2


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    try:
        raw = sys.stdin.read()
        payload = json.loads(raw) if raw.strip() else {}
        sid = payload.get("session_id") or ""
        cwd = payload.get("cwd") or os.getcwd()
        if mode == "stop":
            return stop(payload, sid, cwd)
        if mode == "prompt":
            counter(sid).unlink(missing_ok=True)
            log(f"prompt sid={sid} counter=reset")
            return 0
        log(f"error=unknown-mode {mode!r}")
    except Exception as e:
        log(f"error={mode} {type(e).__name__}: {e}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
