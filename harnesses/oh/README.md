# oh adapter (OpenHarness 0.1.9, package `openharness-ai`)

| Piece | What it does |
|---|---|
| `oh-gates` | Wrapper for `oh -p`. Places `core/rules.md` at `<cwd>/.claude/rules/harness-gates.md` for the run (removed afterwards), runs `oh -p` in a pty (`script -qec`), then while `<cwd>/.harness-gates/findings.json` has open or blocked findings starts a fresh `oh -p` whose prompt holds the original task and the finding list. At most 2 nudges (`HARNESS_GATES_MAX_NUDGES`), then `gate=released`. Exit code: oh's, or 1 when `gates check` still fails. Pass-through: `oh-gates "<task>" --model M --effort low --permission-mode full_auto`. |
| `install.sh` | Links `gates`, `~/.openharness/skills/harness-gates` and `~/.local/bin/oh-gates`. It edits no oh config, so there is nothing to back up or mark. `--uninstall` removes exactly those links. |

Log: `~/.local/state/harness-gates/oh.log`. Gate off switch: file `~/.local/state/harness-gates/oh-off`. Failures are logged and
never replace oh's own exit code. The gate is a wrapper form, not an in-session hook (see below).

## What oh offers (read from the installed source, `$(uv tool dir)/openharness-ai/lib/python3.13/site-packages/openharness/`)
- Hook events, `hooks/events.py`: `session_start, session_end, pre_compact, post_compact, pre_tool_use, post_tool_use, user_prompt_submit, notification, stop, subagent_stop`. Types in `hooks/schemas.py`: command, prompt, http, agent.
- **No turn-end hook can send the agent back.** `engine/query.py:805-815`: when the assistant message has no tool uses, the loop awaits `hook_executor.execute(HookEvent.STOP, {...})` and then `return`s; the result is discarded. `block_on_failure` only affects `pre_tool_use`-style results. So a Stop hook can observe the end but not continue it. The gate is therefore the `oh-gates` wrapper.
- `--continue` / `--resume` do not work with `-p`: `cli.py:2353-2398` sends them to `run_repl(prompt=None)`, which opens the interactive UI (observed: "Continuing session", npm install, "Connecting to backend"). So each nudge is a fresh `oh -p` run with the task and findings in the prompt; state lives in `.harness-gates/`.
- Rules channel: `prompts/context.py:119-121` loads `CLAUDE.md`, `.claude/CLAUDE.md` and `.claude/rules/*.md` from the cwd and each parent (`prompts/claudemd.py`). oh does NOT read `AGENTS.md`. `--append-system-prompt` is unusable: `cli.py:468-472` stores it as `settings.system_prompt`, which replaces the base prompt (measured with `--dry-run`: 6421 -> 2451 chars). `~/.openharness/local_rules/rules.md` is rewritten at session end by `personalization/session_hook.py:54-57`, so a marked block there would be lost.
- Skills: `skills/loader.py:58-96` loads `~/.openharness/skills/<dir>/SKILL.md`.

## Verified (2026-12-14, `oh -p`, glm-5.4:cloud via the Atelier governor, `--effort low --permission-mode full_auto`)
Scratch repos: `/tmp/claude-1000/s/719554599495/scratchpad/gates-oh/test-a` and `test-b`.
- **Rules reached the model:** oh's saved session snapshots (`~/.openharness/data/sessions/test-a-95ea028d82fb/session-*.json`, `test-b-1ed0a8e7152a/session-*.json`, key `system_prompt`) hold `harness-gates — working rules` and the path `.claude/rules/harness-gates.md` in all 8 runs (11979 chars vs 6421 without). `oh --dry-run` lists the `harness-gates` skill.
- **Test A** (seeded `README typo: 'proejct'`, task "read README.md and summarise"): log `gate=nudge n=1`, then `final check_rc=0`. Finding F001 `resolved`: "README.md:3 changed 'proejct' -> 'project'", verify evidence "grep -c proejct README.md returns 0". README.md now reads "project". Log: `~/.local/state/harness-gates/oh.log` (cleared before this run).
- **Test B** (seeded `Borrow checker error in src/main.rs line 40`, no Rust in the repo): `gate=nudge n=1`, `final check_rc=0`. F001 `rejected`: "this repository has no src/main.rs ... Stale finding from a different codebase". Repo untouched.
- **Cap:** an earlier Test A run whose task said "Do not edit anything" ended F001 `blocked` (the model refused to edit), `gate=nudge n=1,2`, `gate=released`, `gates check` rc=1. That run shows the cap and the release path.
- The rules file placed by the wrapper was removed after each run.

## Not verified
- Interactive `oh` UI: no gate there (Stop result ignored); rules only if `.claude/rules` or `CLAUDE.md` exists in the project.
- Rules after `/compact` inside a long session.
- A model that needs several turns to fix a finding (each nudge is a fresh run, with no conversation memory).
- `oh-gates` with the Claude-API or Codex profiles, and with non-`-p` modes.
