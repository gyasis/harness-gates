# codex adapter (Codex CLI 0.165)

| Piece | What it does |
|---|---|
| `gates-hook.py` | One command hook for two events. `SessionStart` returns `hookSpecificOutput.additionalContext` holding `core/rules.md` (also after `/clear` and compaction, because those fire SessionStart). `Stop` returns `{"decision":"block","reason":...}` while `.harness-gates/findings.json` has open or blocked findings, so Codex continues the turn; at most 2 nudges per turn (`HARNESS_GATES_MAX_NUDGES`), then the turn ends. |
| `trust.py` | Codex runs a user hook only when `~/.codex/config.toml` holds its current hash. This asks `codex app-server` (`hooks/list`) for the hash of each harness-gates hook and writes a marked `[hooks.state."<key>"]` block. |
| `install.sh` | Links `gates` and the skill (`~/.agents/skills/harness-gates`), adds two marked-by-`statusMessage` entries to `~/.codex/hooks.json`, runs `trust.py trust`. Backs up `hooks.json` and `config.toml` once per day (`*.bak-harness-gates-<date>`). `--uninstall` removes exactly those entries and the trust block. Re-run it after moving the repo or after another tool reorders `hooks.json` (hook keys are positional). |

Env: `HARNESS_GATES_RULES=pointer` injects a 3-line pointer instead of the full rules. Off switch: create
`~/.local/state/harness-gates/codex-off`. Log: `~/.local/state/harness-gates/codex.log`. Errors are logged and swallowed.

## Hook API (read from the installed binary, 0.165.0)
`codex features list` shows `hooks stable true`. The binary embeds the JSON schemas:
- Event names: `PreModelRequest, PreToolUse, PermissionRequest, PostToolUse, PreCompact, PostCompact, SessionStart, SessionEnd, SubagentStart, SubagentStop, Interrupt`, plus `UserPromptSubmit` and `Stop` (schemas `stop.command.input` / `stop.command.output`).
- `stop.command.input` requires `cwd, hook_event_name:"Stop", last_assistant_message, model, permission_mode, session_id, stop_hook_active, transcript_path, turn_id`.
- `stop.command.output` allows `continue`, `decision` (enum `["block"]`), `reason`, `stopReason`, `suppressOutput`, `systemMessage`. The schema description says `reason` is required with `block`, the same contract as Claude Code.
- Trust: `hooks/list` (app-server) returns each hook's `key` (`<file>:<event>:<group>:<index>`), `currentHash`, `trustStatus`. config.toml `[hooks.state."<key>"] trusted_hash = "<currentHash>"` trusts it. Before trusting, the new hook's `trustStatus` was `untrusted` and it did not run.

## Headless test
`harness-help open codex <model> --run -- exec --skip-git-repo-check -s workspace-write "<task>" < /dev/null`.
`codex exec` defaults to a read-only sandbox, so the model cannot fix a file without `-s workspace-write`. Model:
`ornith-1.5-35b:latest` via the governor (`atelier` provider). The first request carries about 61k tokens (Codex's own prompt), so each model call took several minutes under the shared governor.

## Verified
Live runs on 2026-11-27 with `codex exec` on `ornith-1.5-9b:latest` (governed, provider `atelier`), scratch git repos, hooks trusted by `install.sh`:
- Rules reached the model: the rollout `~/.codex/sessions/2026/11/27/rollout-...01a21d62-58bb-7e81....jsonl` contains `harness-gates — working rules` once (the SessionStart `additionalContext`); log line `rules=injected source=startup ... chars=4752`.
- Test A (seeded README typo "proejct"): `gate=nudge n=1` and `n=2` in the log, the `exec` output shows `hook: Stop` / `hook: Stop Blocked`, the model fixed README.md and ran `gates findings resolve`; final status `resolved`, resolution "README.md now reads 'This project prints greetings.'", `gates check` passed. The nudge cap of 2 held (n=2, then release was never needed).
- Test B (seeded "Borrow checker error in src/main.rs line 40", no Rust in the repo): `gate=nudge n=1`; the model ran `gates findings reject` with the reason "No src/main.rs or any .rs files exist in this repo ... does not apply"; final status `rejected`, repo untouched, `gates check` passed.
- An earlier B variant ("README must be written in French") ended `resolved`: the 9b model translated the README, which satisfies that finding, so it was not a "does not apply" case. The gate still behaved.
- Read-only default: with `codex exec` (read-only sandbox) the model cannot fix files; the gate nudged and the model reasoned toward `block`. Use `-s workspace-write` for fix tests.

## Not verified
- Interactive TUI session (only `codex exec` was run). `/clear` and compaction re-injection (SessionStart `source` = `clear` / `compact`) is read from the schema, UNTESTED: run a TUI session, `/clear`, and grep the rollout for a second `harness-gates — working rules`.
- `gates goals` mirroring of Codex's native goals feature.
- Per-turn cap across a resumed session (counter file key is `session_id-turn_id`).
