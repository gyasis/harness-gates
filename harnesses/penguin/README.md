# penguin adapter (Prism-Shadow penguin-harness, `penguin-cli` 0.2.22)

| Piece | What it does |
|---|---|
| `hooks/stop.mjs` + `hooks/hooks.json` | A penguin **hook package**. Its `stop` command runs when a Task ends. It reads the session's workspace from the Trace (`session_meta.payload.workspace`), then `<workspace>/.harness-gates/findings.json`. While findings are open or blocked it answers `{"decision":"continue","input":<list>}`, so penguin runs another Task in the same `run`. At most 2 consecutive nudges (counted from the Trace, `HARNESS_GATES_MAX_NUDGES` overrides), then silent. |
| `install.sh [agent-id…]` | Per agent (default `default_agent`, data root `$PENGUIN_HOME` or `~/.penguin/data`): marked block with `core/rules.md` in `agent_state/AGENTS.md`, copy of the hook package in `agent_state/hooks/harness-gates/`, link `agent_state/skills/harness-gates`. Backs up `AGENTS.md` as `.bak-harness-gates-<date>`. `--uninstall` removes the block, the package and the link. Re-run it after `core/rules.md` changes: the block is a copy. |

Log: `~/.local/state/harness-gates/penguin.log` (`gate=nudge`, `gate=released`, `error=…`). Errors are logged and swallowed.

## What the docs say (installed `~/.penguin/data/docs`)
- Rules: `guides/agents.md` ("**AGENTS.md** holds the agent's role, rules and working instructions", placeholder `{{AGENTS_MD}}`);
  `guides/agent-loop.md` "Assembling the new context": the system prompt is assembled from `AGENTS.md` and the installed Skills
  and hook packages each time a model context opens (new Session, after compaction, on resume).
- Gate: `guides/agent-loop.md` "Stop hooks": hook point `stop`, "The moment a Task ends"; stdout
  `{ "decision": "continue" | "stop", "input": "…" }`; "The first `continue` wins. Its input … drives the next Task inside the same `run` call."
  Hook packages live in `agent_state/hooks/<name>/hooks.json` and are read from disk ("no cache").
- A hook that crashes or prints non-JSON "never takes the run down".

## Verified 2026-12-14 (`penguin run`, glm-5.4:cloud via the governor, thinking low)
Setup: a copy of the data root in the scratchpad, own server on 127.0.0.1:7381, the installer run with `PENGUIN_HOME` pointing at the copy.
The real server on :7380 and the real data root were not touched. Scratch dir: `/tmp/claude-1000/s/719554599495/scratchpad/gates-penguin/`.
- Rules reached the model: the Trace's `session_meta.system_prompt` contains the `harness-gates:begin` block and the rules text, and lists the `harness-gates` skill
  (`home/projects/default_project/agents/default_agent/traces/2026-12-14/session-2026-12-14-05-38-43-6d95825a_001.jsonl`).
- Test A (`ws-A`, fixable README typo): the model fixed the typo but left F001 open; the Trace holds a `hook` event (`name: harness-gates`, `decision: continue`, `nudge 1/2`)
  and the nudge as a user message; F001 then ended `resolved` with `--evidence` and `--verify-evidence` (`testA.out`, `ws-A/.harness-gates/findings.json`).
- Test B (`ws-C`, finding that does not apply, neutral task "what does README.md say"): the nudge fired (`penguin.log`, sid `…c7fd3c7c`) and F001 ended `rejected` with a reason, README unchanged (`testC.out`).
  An earlier run (`ws-B`, prompt told the model to handle findings) also ended `rejected`, with no nudge needed.

## Not verified
- Web UI and `penguin chat` (same hook points per the docs, not run).
- `penguin run --goal`; the `gate=released` path (cap of 2 nudges).
- The installer against the real data root and the :7380 server. The docs say hook packages and `AGENTS.md` are re-read when a model context opens, so no
  restart should be needed, but that was shown only on a freshly started server.
- `--server http://127.0.0.1:7381` gave HTTP 401 in the test; the runs used the CLI's own server discovery through `PENGUIN_HOME`.

## Use it
```bash
harnesses/penguin/install.sh                 # default_agent
harnesses/penguin/install.sh --uninstall
gates findings add --title "…" --evidence "…"   # in the workspace
penguin run -m '<task>' --provider custom --model-id glm-5.4:cloud --thinking low --approve allow-all --workspace <dir>
```
