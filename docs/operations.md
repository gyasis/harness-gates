# harness-gates operations — what each installer changes, how to undo it, what to check when it misbehaves

Every installer below links `~/.local/bin/gates` and `~/.agents/skills/harness-gates`. It backs up a config file once
per day as `<file>.bak-harness-gates-<date>` before it edits it, and writes marked begin/end blocks.
`--uninstall` removes exactly those blocks. Logs: `~/.local/state/harness-gates/<harness>.log`.

## Install / uninstall map

| Harness | Install | Files it changes | Off switch without uninstalling |
|---|---|---|---|
| Claude Code | skill link only: `~/.claude/skills/harness-gates` | none | remove the link |
| dsh | `harnesses/dsh/install.sh [headless web dsh-tui]` | each profile's `cordis.patch.yml` (one `insert` row) | `/gates off` (per session) |
| codex | `harnesses/codex/install.sh` | `~/.codex/hooks.json` (2 entries), `~/.codex/config.toml` (trust block) | `touch ~/.local/state/harness-gates/codex-off` |
| opencode | `harnesses/opencode/install.sh` | `~/.config/opencode/plugins/harness-gates.js` (link), `~/.config/opencode/AGENTS.md` (pointer block) | `touch ~/.local/state/harness-gates/opencode-off` |
| pi | `harnesses/pi/install.sh` | `~/.pi/agent/extensions/` (link), `~/.pi/agent/AGENTS.md` (one pointer line) | `/gates off` |
| omp | `harnesses/omp/install.sh` | `~/.omp/agent/extensions/` (link); shares pi's AGENTS.md | `/gates off` |
| goose | `harnesses/goose/install.sh` | `~/.local/bin/goose-gates`, `~/.config/goose/.goosehints` (rules block) | run plain `goose` instead of `goose-gates` |
| oh | `harnesses/oh/install.sh` | `~/.local/bin/oh-gates` (link), `~/.openharness/skills/harness-gates` (link); oh's own config untouched | run plain `oh -p` instead of `oh-gates`, or `touch ~/.local/state/harness-gates/oh-off` (gate only) |
| penguin | `harnesses/penguin/install.sh [agent-id …]` (default `default_agent`) | `<data root>/projects/default_project/agents/<id>/agent_state/`: `AGENTS.md` (rules block), `hooks/harness-gates/` (copy), `skills/harness-gates` (link) | `--uninstall`, or turn off **Enable hooks** on the agent |
| kimi | `harnesses/kimi/install.sh` | `~/.kimi-code/config.toml` (`[[hooks]]` block), `~/.agents/AGENTS.md` (pointer block) | `HARNESS_GATES_KIMI_OFF=1` |
| gemini | `harnesses/gemini/install.sh` | `~/.gemini/settings.json` (AfterAgent hook), `~/.gemini/GEMINI.md` (`@` import) | `HARNESS_GATES_OFF=1` |

Several harnesses read `~/.agents/AGENTS.md`, so it only ever holds a pointer, never the full rules.

## Troubleshooting

| Symptom | Cause | Fix |
|---|---|---|
| Agent says "done" with findings open | gate not loaded, or it ran in the wrong folder | the log must show a `loaded`/`gate=` line; the gate reads `<session cwd>/.harness-gates/findings.json` |
| codex: hook never runs | trust hash is stale (codex upgraded, repo moved, or `hooks.json` reordered: keys are positional) | re-run `harnesses/codex/install.sh` |
| opencode: nudge logged, nothing happens | plain `opencode run` exits at the first idle | use `opencode serve` + `opencode run --attach`, or the TUI |
| opencode: plugin not loaded | file not `~/.config/opencode/plugins/*.js` (opencode ignores `.mjs` and `plugin/`) | re-run the installer; the log's `loaded` line is the proof |
| omp: `Prompt dropped before provider dispatch` | follow-up sent without `deliverAs:"followUp"` | use the shipped extension unchanged |
| goose: run exits rc=1 after 2 retries | that is the gate: `gates check` still failed at the retry cap | resolve, reject or block the findings |
| goose: no gate in `goose session` | goose has no hooks; the gate covers recipe runs only | use `goose-gates "<task>"` |
| oh: `oh -p … --continue` opens the interactive UI | oh 0.1.9 routes `--continue`/`--resume` to the REPL and drops `-p` | `oh-gates` re-runs with a fresh `oh -p` whose prompt holds the task and the findings |
| oh: `--append-system-prompt` loses oh's tool instructions | oh replaces its base prompt with that text (prompt 6421 -> 2451 chars) | rules go in `<cwd>/.claude/rules/` via `oh-gates` instead |
| kimi: `kimi -p` not gated | the Stop continuation runs after `-p` has exited | use ACP or the TUI |
| kimi: HTTP 403 on `kimi-code/k3` | subscription has no Kimi Code access | pick another configured model |
| gemini: `UNSUPPORTED_CLIENT` | Google refuses the `oauth-personal` login | needs a working login; `~/.local/bin/gemini` is a personal wrapper, the real CLI is under `~/.nvm` |
| Same finding nudged forever | cannot happen: at most 2 nudges per turn, then release (`gate=released`) | check the log for `gate=released` |
| Agent "resolves" something that does not apply | model chose the wrong verb | `gates findings reject --id F00N --reason "…"`; the nudge text lists reject and block |

## UNTESTED (one list)

- penguin: Web UI and `penguin chat`; `--goal`; the 7380 server on the real data root (installer not run there); `gate=released` path.
- dsh: web UI and dsh-tui profiles (`./install.sh web dsh-tui`, then `/gates status`).
- codex: interactive TUI; rules re-injected after `/clear` and compaction.
- codex 0.172: verification ran on 0.165. Re-run the installer so the trust hashes match, then run one Test A.
- opencode: TUI, `web`, a governed local model, the second nudge and `gate=released` path.
- pi / omp: TUI `/gates`; thinking-on runs; omp `--goal`.
- goose: interactive `goose session` (rules only, no gate); whether the retry prompt shows the check output.
- oh: interactive TUI (no gate there: the Stop hook result is ignored); `oh-gates` with a task that edits across several turns; non-`-p` flows; full conversation resume at a nudge (each nudge is a fresh run).
- kimi: Test B ended `blocked` ("The README is not French"), not `rejected`; the pointer-only AGENTS.md block.
- gemini: everything live (Tests A and B, the `@` import, `decision:"deny"` retry).
- Claude Code: no gate hook; it relies on its own Stop hooks plus the skill.
