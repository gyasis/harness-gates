# pi + omp adapter (pi 1.5.0, omp 18.14.2)

One extension serves both harnesses. `omp/harness-gates.ts` and `omp/install.sh` are symlinks into this folder.

| Piece | What it does |
|---|---|
| `harness-gates.ts` | `before_agent_start` appends `core/rules.md` to the system prompt of every run (pi: string, omp: string[]; skipped when already present). The gate sends the agent back while `<cwd>/.harness-gates/findings.json` has open or blocked findings, at most 2 times per prompt. `/gates [status\|on\|off]` toggles it for the session. |
| `install.sh [--uninstall]` | Run from `harnesses/pi/` or `harnesses/omp/` (the folder picks the harness). Links `gates` and the `harness-gates` skill, mounts the extension in `<agent>/extensions/`, and adds one marked pointer line to `~/.pi/agent/AGENTS.md` (shared by pi and omp; backup first). `--uninstall` removes only what it added. |

## Gate event
- pi: `agent_before_settle` (docs/extensions.md: "the final actionable boundary: it can append session entries and request one continuation"). The handler returns `{ entries: [..., custom_message], continue: true }`.
- omp: no before-settle event. `agent_end` calls `pi.sendUserMessage(text, { deliverAs: "followUp" })`. Without `deliverAs` the call fails with `Extension sendUserMessage failed: Prompt dropped before provider dispatch.` (seen live).
- Log: `~/.local/state/harness-gates/<pi|omp>.log`. Env: `HARNESS_GATES_MAX_NUDGES`, `HARNESS_GATES_HARNESS=omp` to force the omp path.

## Verified (2026-11-27, ornith-1.5-35b via the governor, `--thinking off`, headless under `script -qec`)
Evidence came from a `before_provider_request` probe extension (outside the repo) that logged each request payload.
- pi test A (seeded README typo): rules text in the provider request; log `gate=nudge n=1 open=1`; nudge text in 5 later requests; F001 ended `resolved` with evidence and verify_evidence.
- pi test B (finding "document the --turbo flag", no such flag): nudge once, F001 ended `rejected` with a reason.
- omp test B: same finding, nudge via followUp reached the provider (3 requests carry it), F001 ended `rejected` with a reason.
- omp test A: see the omp README.

## Not verified
- Interactive TUI sessions (`/gates` command output, notifications). Only `-p` runs were tried.
- Behaviour with `--thinking` on: the governor queue made runs exceed pi's 5-minute request timeout.
