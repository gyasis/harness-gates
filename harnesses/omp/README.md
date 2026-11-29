# omp adapter (18.14.2)

Same extension as pi: `harness-gates.ts` and `install.sh` here are symlinks to `../pi/`. See `harnesses/pi/README.md` for the design, the install steps and the pi evidence.

omp specifics:
- The extension runs the omp path when the executable is `omp` (or `HARNESS_GATES_HARNESS=omp`). `before_agent_start` takes `systemPrompt` as `string[]`.
- omp has no before-settle event. The gate runs in `agent_end` and calls `pi.sendUserMessage(text, { deliverAs: "followUp" })`. A plain `sendUserMessage(text)` from `agent_end` fails with `Prompt dropped before provider dispatch.`
- Native `/goal` and `--goal` stay as they are. Mirror evidence into `gates goals` by hand.
- `~/.omp/agent/AGENTS.md` is a symlink to `~/.pi/agent/AGENTS.md`, so the one pointer line serves both.

## Verified (2026-11-27, ornith-1.5-35b via the governor, `omp -p --thinking off` under `script -qec`)
Evidence: a `before_provider_request` probe extension (outside the repo) logging each payload.
- Test A (seeded README typo): the working rules text is in the provider request (9 request lines); log `gate=nudge n=1 open=1`; the nudge text is in 7 later requests; F001 ended `resolved` with resolution and verify_evidence; README fixed.
- Test B (finding "document the --turbo flag", no such flag): one nudge; F001 ended `rejected` with a reason that names the missing flag.

## Not verified
- Interactive TUI (`/gates`), `--goal` mode, and runs with thinking on.
