# goose adapter (goose 1.56.0)

goose has no lifecycle hooks, so the end-of-turn gate is a **recipe retry check**, not a hook. It is
enforced only for runs started through the recipe (`goose-gates`); an interactive `goose session` gets
the rules (instruction-only) and no gate.

| Piece | What it does |
|---|---|
| `gates.yaml` | Recipe. `retry: {max_retries: 2, checks: [{type: shell, command: gates check}]}`. goose runs the check when the agent finishes; a non-zero exit sends the run back for another attempt, at most 2 retries, then it ends. |
| `goose-gates "<task>" [goose run flags]` | Wrapper. Inlines `gates rules` into a temp copy of `gates.yaml` (goose rejects `--system` together with `--recipe`), sets `--max-tool-repetitions 3` (`GATES_MAX_REPEAT` overrides), runs `goose run --recipe`. Headless, in the current directory (the check reads `./.harness-gates`). |
| `install.sh` | Links `gates`, the `harness-gates` skill (`~/.agents/skills`) and `goose-gates` into `~/.local/bin`; writes the rules into a marked block in `~/.config/goose/.goosehints` (backup `.goosehints.bak-harness-gates-<date>`). `--uninstall` removes exactly that block. |

`--max-tool-repetitions N` is goose's native circuit breaker (same tool, identical parameters, N times in a row).
`GOOSE_MODE=approve|smart_approve` is its native destructive-action prompt.

## Verified 2026-11-27 (ornith-1.5-35b, resident on the Atelier host, pinned lane because the governed lane queued for minutes per turn)
- Recipe validates (`goose recipe validate gates.yaml`); `--render-recipe` shows the rules inlined.
- The rules reached the session: the stored session `recipe_json` (`~/.local/share/goose/sessions/sessions.db`) contains `harness-gates — working rules` for both runs.
- Test A (typo finding): the model ran `gates findings next`, fixed `README.md` ("projct"/"teh" -> "project"/"the"), ran `gates findings resolve ... --verify-evidence ...`, then `gates check` ("check passed"). Final status `resolved`, with evidence.
- Test B (finding that does not apply): the model read the repo and ran `gates findings reject --id F001 --reason "..."`. Final status `rejected`.
- `--system` + `--recipe` is rejected by goose ("cannot be used with"), hence the inlining.

- Gate (Test C): open finding, task "say hello". goose printed `hello` three times (the run plus 2 retries), then `Error: Maximum retry attempts (2) exceeded. Unable to complete the task successfully.` and exited rc=1; the finding stayed open. So `gates check` as a retry check does block completion. At the cap the run ends as a failure (non-zero exit), it does not pass silently.
- `.goosehints`: a plain `goose run --no-session -t` (no recipe) in `/tmp` quoted `# harness-gates — working rules for any coding agent` from its instructions, so the global block loads.

## Not verified (UNTESTED)
- Interactive `goose session` / Goose Desktop: rules load from `.goosehints`, but there is no gate there.
- That the retry check output is shown to the model on a retry (the log shows the retry, not the prompt it received). Check: inspect the `messages` table of a Test C session for the retry turn.
- Rules in a provider request (only the stored session `recipe_json` and the model quoting the hints were seen).
- The governed lane: runs used the pinned Ornith-1.5-35b already resident on the host, because the governed lane queued minutes per turn under shared load.
