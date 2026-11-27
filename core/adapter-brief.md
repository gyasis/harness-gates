# Brief: build the harness-gates adapter for one harness

You are building `harnesses/<HARNESS>/` in the harness-gates repo (`gates where` prints its path).
The goal: `<HARNESS>` follows `core/rules.md` and cannot end a turn while findings are open, just as dsh
already does. Read these first, in this order:

1. `core/rules.md`: what every agent must follow.
2. `core/translation.md`: the row-by-column plan and the **adapter recipe**. Your harness's column is the spec.
3. `harnesses/dsh/`: the working reference (plugin, installer, README with its verification record).
4. `harnesses/<HARNESS>/README.md`: the plan and the open question for this harness.

## Tools you may use
- Shell, plus the harness's own `--help`, `debug` and `list` subcommands, for every flag and path. Never use memory.
- The installed package's own docs and types (`$(npm root -g)/<pkg>/README.md`, `docs/`, `*.d.ts`) for hook and
  event names.
- `grep -i <topic> ~/Documents/code/codebook/SCRIPTS.md ~/Documents/code/codebook/INDEX.md` for existing tools
  and runbooks. `harness-help <harness>` shows how to open it on a model. `ponytail.md` in the codebook shows
  how the same kind of extension was wired for pi, omp and dsh.
- `graphiti-cli search "<harness> hooks extension"` and `session-search "<harness>"` for earlier work.
- `gates goals` and `gates findings` for your own work. Run `gates check` before you report.

## Steps
1. `gates goals create --brief "<HARNESS> adapter" --goal "inspect::Confirm the hook/extension API from the installed docs" --goal "build::Write the adapter and installer" --goal "verify::Live test with a seeded finding" --goal "record::Update README and translation.md"`.
2. **Inspect.** Find the exact event that fires when the agent is about to end its turn, and how to send it back
   (a message, a non-zero exit, a "continue" result). Quote the file you read in your evidence.
3. **Build** the smallest adapter that does the four recipe steps. Put the code in `harnesses/<HARNESS>/`.
   `install.sh` must link the skill, back up any config before editing it, add a marked block, and support
   `--uninstall`. Log failures to `~/.local/state/harness-gates/<HARNESS>.log`, and never break the harness's own turn.
4. **Verify live** on a governed local model (`harness-help open <HARNESS> <model> --run -- "<task>"`), in a scratch
   git folder with one seeded finding (`gates findings add …`). Pass means the rules show in what reached the
   model (session log or provider request), the log shows the nudge, and the finding ends resolved or rejected
   with evidence. Then run a second test with a finding that does not apply: it must end **rejected**, not resolved.
5. **Record** the evidence in `harnesses/<HARNESS>/README.md` and turn the verified cells in `core/translation.md` to ✓.

## Limits
- Don't edit the harness's global config without a backup, and never edit another harness's files.
- Never install MCP servers for this. Tools come from CLIs and skills.
- Don't commit or push unless the user asks. Report anything still UNTESTED by name.
