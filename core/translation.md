# Translation layer — Claude Code mechanisms → every harness

This file shows how each Claude Code mechanism behind `core/rules.md` is carried into each harness.
Sources: Gyasi's `~/.claude` rules and hooks, the inventory taken 2026-11-26 (versions below), and
FableCodex's Codex mapping (upstream `references/fable-to-codex-map.md`).

**Legend:**
- **N**: the harness has this natively.
- **H**: a hook or plugin enforces it.
- **S**: a skill or the AGENTS.md block teaches it, with no enforcement.
- **—**: the harness has no way to do it.
- `✓` means verified live. Every other cell is the design, still UNTESTED.

| Mechanism (Claude Code) | codex 0.165 (0.172 installed, re-verify) | opencode 1.19 | pi 1.5 | omp 18.14 | goose 1.56 | kimi 2.7 | dsh 0.2.2 | gemini 0.49 |
|---|---|---|---|---|---|---|---|---|
| Global rules file (`CLAUDE.md`) | AGENTS.md | `~/.config/opencode/AGENTS.md` pointer | `~/.pi/agent/AGENTS.md` pointer ✓ | same file (symlink) ✓ | `~/.config/goose/.goosehints` ✓ | `~/.agents/AGENTS.md` pointer | `~/.agents/AGENTS.md`, system section ✓ | `~/.gemini/GEMINI.md` `@`-import |
| Skills (`~/.claude/skills`) | `~/.agents/skills` | `~/.agents/skills` | symlink in `~/.pi/agent/skills` ✓ | symlink in `~/.omp/agent/skills` ✓ | `~/.agents/skills` | `~/.agents/skills` | `~/.agents/skills` | `~/.agents/skills` |
| Rules survive compaction (SessionStart hook) | SessionStart `additionalContext` (H) ✓ startup | `experimental.chat.system.transform` plugin (H) ✓ | `before_agent_start` ext (H) ✓ | same ext, `string[]` (H) ✓ | `.goosehints` / recipe instructions (S) ✓ | AGENTS.md pointer, re-read per prompt (S) | system-prompt section (H) ✓ | GEMINI.md (S) |
| Done-gate (Stop hook) | Stop hook `decision:block` (H) ✓ exec | `session.idle` + `promptAsync` (H) ✓ serve/attach; not `run` | `agent_before_settle` `continue:true` (H) ✓ | `agent_end` + `sendUserMessage(followUp)` (H) ✓ | recipe `retry` check `gates check` (H) ✓ `goose-gates` only | Stop hook exit 2 (H) ✓ ACP/TUI; not `-p` | `agent/turn-stopping` (H) ✓ | `AfterAgent` `decision:deny` (H), login rejected |
| Goal tracking | native `goals` (N) + `gates goals` | `gates goals` (S) | `gates goals` (S) | `/goal` (N) + `gates goals` | recipe steps + `gates goals` (S) | `gates goals` (S) | `/goal` (N) + `gates goals` | `gates goals` (S) |
| Circuit breaker (retry-guard PreToolUse) | PreToolUse? (H, unverified) | plugin (H) | `tool_call` ext (H) | ext (H) | `--max-tool-repetitions` (N) | PreToolUse (H) | plugin guard (H, to build) | hooks (H) |
| Destructive-command 3× confirm | exec-policy rules (N) | permission config (N) | `tool_call` ext (H) | ext (H) | `GOOSE_MODE` approve (N) | PreToolUse (H) | approval policy (N) | `--policy` (N) |
| Graphiti gate / recall-first | skill `graphiti` (S) | skill (S) | `recall-first.ts` (H) | skill (S) | skill (S) | UserPromptSubmit (H) | skill (S) | skill (S) |
| Design guards (accent edge, scrollbar) | — (S) | plugin (H) | ext (H) | ext (H) | — (S) | PreToolUse (H) | plugin (H) | hooks (H) |
| Subagent model tiering | `codex agents` (S) | agent config (S) | — | subagents (S) | sub-recipes (S) | `--agent` (S) | agent-team per-child model (N) | — |
| Toolbelt (CLIs via skills, not MCP) | `gates toolbelt` (S) | (S) | (S) | (S) | (S) | (S) | (S) ✓ | (S) |
| Headless run | `codex exec -s workspace-write` ✓ | `opencode serve` + `run --attach` ✓ | `pi -p` (pty) ✓ | `omp -p` (pty) ✓ | `goose-gates "<task>"` ✓ | `kimi acp` ✓ (`-p` ungated) | `dsh headless` ✓ | `gemini -p --skip-trust` |

## Adapter recipe (one per harness, under `harnesses/<name>/`)

1. **Skill:** link `skills/harness-gates` into the skill directory the harness reads.
2. **Rules:** add the always-on rules where the harness keeps them. That is a system-prompt hook where
   one exists, otherwise its global instructions file or `gates project on`.
3. **Gate:** at end of turn, run `gates check --json` (or read `.harness-gates/findings.json`). While it
   fails, send the agent back with the list. Cap the nudges per turn, then let the turn end.
4. **Native goals:** where the harness has its own, keep it, and record evidence in `gates goals` too.
5. **Verify** the adapter live on a governed local model, with a seeded finding, and record what reached
   the model (session log or provider request), not what the model says. Update the cell to ✓.

## Status

| Harness | Adapter | Verified |
|---|---|---|
| dsh | `harnesses/dsh/` plugin + installer | headless ✓ 2026-11-26 (Ornith-1.5-35B, governed): rules in the system prompt (session log), gate nudged, model resolved one finding and rejected one. Web UI and dsh-tui: not mounted, UNTESTED |
| codex | `harnesses/codex/` hook + `trust.py` + installer | exec ✓ 2026-11-27 (Ornith-1.5-9B, governed): rules in the rollout, gate nudged, one resolved, one rejected. TUI and `/clear` re-injection UNTESTED |
| opencode | `harnesses/opencode/` plugin + installer | serve+attach ✓ 2026-11-27 (kimi-k2.7-code, Ollama Cloud login): rules in 10/10 provider requests, one resolved, one rejected. One-shot `run` has no gate; local model, TUI, web UNTESTED |
| pi | `harnesses/pi/` extension + installer | `-p` ✓ 2026-11-27 (Ornith-1.5-35B, governed, thinking off): rules in provider request, one resolved, one rejected. TUI `/gates` UNTESTED |
| omp | same extension (symlinks into `harnesses/pi/`) | `-p` ✓ 2026-11-27 (same model): one resolved, one rejected. TUI, `--goal` UNTESTED |
| goose | `harnesses/goose/` recipe + `goose-gates` wrapper + installer | ✓ 2026-11-27 (Ornith-1.5-35B, pinned lane): hints load, one resolved, one rejected, open finding fails the run (rc=1 after 2 retries). Interactive `goose session` has rules only, no gate |
| kimi | `harnesses/kimi/` hook + installer | ACP ✓ 2026-11-27 (gpt-oss:20b via kimi's Ollama Cloud; `kimi-code/k3` returns 403): rules in wire log, one resolved; the does-not-apply finding ended `blocked`, not `rejected`. `-p` ungated |
| gemini | `harnesses/gemini/` hook + installer | hook logic tested offline only. Live UNTESTED: the existing login is rejected (`UNSUPPORTED_CLIENT`) |
| claude | reference: your existing `~/.claude` hooks | n/a |
