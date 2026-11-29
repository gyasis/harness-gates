# opencode adapter (opencode 1.19.5)

| Piece | What it does |
|---|---|
| `harness-gates.mjs` | opencode plugin (`@opencode-ai/plugin`). `experimental.chat.system.transform` appends `core/rules.md` to the system prompt of every request. On `session.idle` it reads `<directory>/.harness-gates/findings.json` and, while findings are open or blocked, sends the list back with `client.session.promptAsync` (max 2 per user turn; a `chat.message` that is not ours resets the count). Sub-agent sessions (with a `parentID`) are skipped. |
| `install.sh` | Links `~/.local/bin/gates`, `~/.agents/skills/harness-gates` and `~/.config/opencode/plugins/harness-gates.js`; appends a marked pointer block to `~/.config/opencode/AGENTS.md` (backup first if the file exists). `--uninstall` removes the plugin link and exactly that block. |

Env: `HARNESS_GATES_RULES=pointer` (3-line pointer instead of the full rules), `HARNESS_GATES_MAX_NUDGES=N`.
Off switch: `touch ~/.local/state/harness-gates/opencode-off`. Log: `~/.local/state/harness-gates/opencode.log`.

## What the installed types say
- Plugin type: `~/.config/opencode/node_modules/@opencode-ai/plugin/dist/index.d.ts` (1.18.4). `Hooks` has
  `event`, `chat.message`, and `"experimental.chat.system.transform"?: (input: {sessionID?, model}, output: {system: string[]})`.
- Idle event: `@opencode-ai/sdk` `dist/gen/types.gen.d.ts`: `EventSessionIdle = { type: "session.idle"; properties: { sessionID } }`.
- Follow-up message: `client.session.prompt` / `client.session.promptAsync` (`body.parts: [{type:"text", text}]`, `path.id`).
- Plugin loading: the binary only loaded a file from `~/.config/opencode/plugins/` when it ended in `.js`
  (the same file linked as `.mjs`, or in `plugin/`, was never loaded; `opencode debug config` still shows `"plugin": []`).
  The `loaded` line in the log is the proof.


## Verified (2026-11-27, `opencode serve` + `opencode run --attach`, kimi-k2.7-code on the harness's own Ollama Cloud login)
- Rules reached the model: a logging proxy in front of the provider saw `harness-gates — working rules` in 10 of 10
  chat requests (system prompt, from `experimental.chat.system.transform`).
- Test A (seeded README typo): `gate=nudge n=1`, `gate=prompt-sent error=none`; the nudge text arrived as a user message in
  the next provider request; the model fixed the typo and the finding ended `resolved` with evidence and verify
  `grep -n 'project' README.md`; `gates check` passed.
- Test B (finding that does not apply): same nudge; the finding ended `rejected`, reason "spelling is already correct".
- `install.sh` run twice (idempotent) and `--uninstall` (removes the plugin link and the AGENTS.md block only).

## Limits
- `opencode run` without `--attach` exits at the first `session.idle`: the nudge is sent but never processed. The gate
  works where the process outlives the idle (`opencode serve`, `run --attach`; TUI and `web` UNTESTED). One-shot `run`
  still gets the rules in the system prompt but no gate.
- `client.session.prompt` (blocking) from the idle handler returned in 20 ms without starting a turn (idle fires before the
  runner is released); `promptAsync` works.
- UNTESTED: a governed local model. mac-local/ornith-1.5-9b did not answer inside the provider's 300 s header timeout while
  the governor was busy. Owed: `opencode serve --port 14096` in a seeded repo, then
  `opencode run --attach http://127.0.0.1:14096 --dir <repo> -m mac-local/ornith-1.5-9b:latest "<task>"`.
- UNTESTED: the second nudge (cap 2) and the `gate=released` path.
