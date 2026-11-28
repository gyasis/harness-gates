# kimi adapter (kimi-code 2.7.2)

| Piece | What it does |
|---|---|
| `kimi-gates.py` | Hook script. `stop`: runs `gates check --json` in the session cwd (from the hook's stdin JSON) and, while findings are open or blocked, exits 2 with the list on stderr (max 2 per session turn-chain). `prompt`: resets that counter. |
| `install.sh` | Links `~/.local/bin/gates` and `~/.agents/skills/harness-gates`; writes a marked pointer block (`gates rules`, `gates check`) into `~/.agents/AGENTS.md`; appends a marked `[[hooks]]` block (UserPromptSubmit, Stop) to `~/.kimi-code/config.toml`. Backups: `<file>.bak-harness-gates-<date>`. `--uninstall` removes exactly those blocks. |

Log: `~/.local/state/harness-gates/kimi.log`. `HARNESS_GATES_KIMI_OFF=1` silences the gate.

## Hook semantics (read from the kimi binary's embedded source, `externalHooks/internal/runHook.ts`, `agentExternalHooksService.ts`)
- Hook payload: JSON on stdin, snake_case (`session_id`, `cwd`, `hook_event_name`, ...).
- Exit 2 = block; stderr is the reason. Any other non-zero exit is a logged hook failure and does not block.
  Exit 0 with JSON stdout blocks only through `hookSpecificOutput.permissionDecision = "deny"`.
- Stop + block: kimi appends the reason as a user message (`origin: system_trigger / stop_hook`) and starts a new turn.
- Stop runs after the turn ends, asynchronously. `kimi -p` exits before the continuation runs, so headless `-p` cannot be gated.
- SessionStart output is not injected into the model, so rules go in AGENTS.md instead (read by kimi from `~/.agents/AGENTS.md`).
- UserPromptSubmit exit-0 stdout IS appended to the prompt (not used here).

## Verified (2026-11-27, ACP session, `ollama-cloud/gpt-oss:20b`, scratch repo)
- Rules reached the model: `harness-gates — working rules` is in the session `wire.jsonl` (agentsMdFiles lists `~/.agents/AGENTS.md`).
- Test A (typo finding): Stop nudged once (`gate=nudge n=1`), wire shows the `stop_hook` user message,
  the model fixed README.md and resolved F001 with evidence.

## Not verified
- Test B (finding that does not apply, "README must be in French"): the gate nudged and F001 ended `blocked` with the reason
  "The README is not French", not `rejected`. No fake resolve, but not the outcome the test wants. Owed: re-run with a
  clearly inapplicable finding (e.g. a missing `src/main.rs`).
- `kimi -p` headless: gate fires and logs, but the continuation never runs (process exits first).
- The default model `kimi-code/k3` returns HTTP 403 (subscription lacks Kimi Code access), so tests used the configured Ollama Cloud model.

## Rules block is a pointer
`~/.agents/AGENTS.md` is shared with other harnesses, so the installer writes a short pointer block
(`gates rules`, `gates check`) instead of the full rules. The full rules reached the model in the
Test A run, when the block still held them; the pointer version is UNTESTED in kimi.
