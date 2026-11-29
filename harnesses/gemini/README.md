# gemini adapter (Gemini CLI 0.49.0)

`~/.local/bin/gemini` is a personal wrapper that shadows the real CLI; the real one is
`~/.nvm/versions/node/*/bin/gemini`. The adapter never touches the wrapper.

| Piece | What it does |
|---|---|
| `gemini-gates.mjs` | `AfterAgent` hook. While `<cwd>/.harness-gates/findings.json` has open or blocked findings it prints `{"decision":"deny","reason":...}`; Gemini sends `reason` to the agent as a new prompt and retries. Max 2 nudges per turn (`stop_hook_active=false` starts a new turn). Errors go to `~/.local/state/harness-gates/gemini.log` and are swallowed. `HARNESS_GATES_OFF=1` disables it. |
| `install.sh` | Links `gates` and the skill; writes a marked block in `~/.gemini/GEMINI.md` that imports `core/rules.md` (`@/abs/path`, so edits apply at once); merges the hook into `~/.gemini/settings.json` (all other keys kept, backup `<file>.bak-harness-gates-<date>`). `--uninstall` removes exactly those. |

Event source: `bundle/docs/hooks/reference.md` in the installed package, section `AfterAgent`:
`decision: "deny"` + `reason` = "sent to the agent as a new prompt"; exit code 2 with stderr does the same.

## Verified (2026-11-27)
- Hook logic, driven with simulated `AfterAgent` stdin: open finding gives deny JSON, nudge 1 and 2 logged,
  third stop released (`gate=released`), clean findings give no output, `HARNESS_GATES_OFF` gives no output,
  malformed stdin logs an error and exits 0.
- install / uninstall / reinstall round trip leaves the other `settings.json` keys intact.

## NOT verified: no live Gemini run was possible
`gemini -p` fails before any model call: `IneligibleTierError ... UNSUPPORTED_CLIENT: This client is no longer
supported for Gemini Code Assist for individuals` (the existing `oauth-personal` login). So these are UNTESTED:
- the `@/abs/path` import in `GEMINI.md` reaches the model (absolute paths outside the project may be refused);
- Gemini honours `decision: "deny"` from `AfterAgent` and retries;
- Tests A (fixable finding resolved with evidence) and B (non-applicable finding rejected).
Check owed once a working login exists (new auth, not a paid key): in a scratch git repo seed a finding, run
`gemini -p "<task>" --skip-trust`, and grep `~/.local/state/harness-gates/gemini.log` for `gate=nudge`.
