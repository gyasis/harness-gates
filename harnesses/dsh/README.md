# dsh adapter (DeepSeek Harness 0.2.2)

| Piece | What it does |
|---|---|
| `dsh-gates.mjs` | Cordis plugin. Adds `core/rules.md` as a system-prompt section on every step. At `agent/turn-stopping` it sends the agent back while `.harness-gates/findings.json` has open or blocked findings (max 2 per turn). Adds `/gates [status|check|on|off]` in the web UI and dsh-tui. |
| `install.sh [profile…]` | Links `~/.local/bin/gates` and `~/.agents/skills/harness-gates`, then adds a marked `insert` row to each profile's `cordis.patch.yml` (backup first). `--uninstall` removes exactly that row. Default profiles: headless, web, dsh-tui. |

Config on the patch row: `config: { rules: pointer }` injects a 3-line pointer instead of the full rules.
`maxNudges: N` changes the cap. Log: `~/.local/state/harness-gates/dsh.log`.

## Verified (2026-11-26, headless profile, Ornith-1.5-35B via the governor)
- The rules reached the model: `harness-gates — working rules` appears in the session log
  (`~/.dsh/sessions/<cwd>/<session>/session.v4.jsonl.zstd`).
- A seeded fixable finding (README typo): the gate nudged once; the model fixed the typo and resolved it with
  evidence; `gates check` passed.
- A seeded finding that does not apply: after the nudge text gained `reject`, the model rejected it with a
  reason instead of marking it resolved.
- The working folder comes from `agent.session.header.cwd` (logged as `cwdFrom=session.header.cwd`).

## Not verified
- Web UI and dsh-tui profiles are not mounted yet: `./install.sh web dsh-tui`, then check `/gates status`.

## Use it
```bash
harnesses/dsh/install.sh headless web dsh-tui   # mount in the named profiles
harnesses/dsh/install.sh --uninstall            # remove the patch rows
gates findings add --title "…" --evidence "…"   # seed a finding in the working folder
tail -f ~/.local/state/harness-gates/dsh.log    # loaded / gate=nudge / gate=released lines
```
In a session: `/gates status` shows the mode and the open findings, `/gates off` silences the rules and the gate
for that session, `/gates on` restores them. Troubleshooting and the full
UNTESTED list: `docs/operations.md`.
