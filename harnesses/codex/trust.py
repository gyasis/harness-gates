#!/usr/bin/env python3
"""trust.py — trust or untrust the harness-gates hooks in ~/.codex/config.toml.

Usage: trust.py trust|untrust
trust: asks `codex app-server` (hooks/list) for the current hash of each hook whose statusMessage is
"harness-gates" and writes a marked block of [hooks.state."<key>"] tables to config.toml.
untrust: removes that block. Codex only runs a user hook whose trusted_hash matches its current hash.
"""
import json
import re
import subprocess
import sys
from pathlib import Path

CONFIG = Path.home() / ".codex/config.toml"
BEGIN = "# harness-gates:begin (managed by harness-gates/harnesses/codex/install.sh)"
END = "# harness-gates:end"


def strip_block(text):
    return re.sub(r"\n?" + re.escape(BEGIN) + r".*?" + re.escape(END) + r"\n?", "\n", text, flags=re.S)


def our_hooks():
    p = subprocess.Popen(["codex", "app-server"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    def send(o):
        p.stdin.write(json.dumps(o) + "\n")
        p.stdin.flush()
    try:
        send({"id": 1, "method": "initialize", "params": {"clientInfo": {"name": "harness-gates", "version": "0"}}})
        send({"method": "initialized"})
        send({"id": 2, "method": "hooks/list", "params": {"cwds": [str(Path.home())]}})
        for line in p.stdout:
            m = json.loads(line)
            if m.get("id") == 2:
                hooks = m["result"]["data"][0]["hooks"]
                return [h for h in hooks if h.get("statusMessage") == "harness-gates"]
    finally:
        p.kill()
    raise SystemExit("trust.py: no hooks/list reply from codex app-server")


def main():
    mode = sys.argv[1] if len(sys.argv) > 1 else ""
    if mode not in ("trust", "untrust"):
        raise SystemExit(__doc__)
    text = CONFIG.read_text(encoding="utf-8") if CONFIG.exists() else ""
    text = strip_block(text).rstrip("\n") + "\n"
    if mode == "trust":
        hooks = our_hooks()
        if not hooks:
            raise SystemExit("trust.py: no harness-gates hooks in hooks.json; run install.sh first")
        lines = [BEGIN]
        for h in hooks:
            lines += [f'[hooks.state."{h["key"]}"]', f'trusted_hash = "{h["currentHash"]}"', "enabled = true", ""]
        lines.append(END)
        text += "\n" + "\n".join(lines) + "\n"
        print(f"trusted {len(hooks)} hook(s) in {CONFIG}")
    else:
        print(f"removed harness-gates trust block from {CONFIG}")
    CONFIG.write_text(text, encoding="utf-8")


main()
