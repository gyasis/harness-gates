# Shared toolbelt — CLIs every harness can use

Every tool here is a plain command on `PATH` (`~/.local/bin`). It works the same in every harness's shell tool.
Get exact flags from `<tool> --help`, never from memory. The full list (~350 tools) is
`~/Documents/code/codebook/SCRIPTS.md`, and the runbooks are `~/Documents/code/codebook/INDEX.md`. Grep them;
don't read them whole.

| Need | Tool | Example |
|---|---|---|
| Discipline ledger (this project) | `gates` | `gates check`, `gates goals next`, `gates findings add …` |
| Does a tool / runbook already exist? | grep the catalogs | `grep -i screenshot ~/Documents/code/codebook/SCRIPTS.md` |
| Does a project already exist? | `proj-locate` | `proj-locate <name>` |
| Past recipes, preferences, findings | `graphiti-cli` | `graphiti-cli search "<3-6 keywords>"` |
| What did an earlier session do? | `session-search` | `session-search "<topic>"` |
| Plans and the dev diary | `prd` | `prd list`, `prd diary <slug> append --done "…"` |
| Credentials | `cred` | `cred verify <svc>`, `cred checkout <svc> --exec '<cmd>'` |
| Web search and fetch (keyless) | `trawl` | `trawl search "<q>"`, `trawl fetch <url>` |
| Grounded or deep research (paid, guarded) | `ogs`, `hypersearch` | `ogs --help` (read the cost guard) |
| Look at a page or screenshot | `pw-shot`, `gentle-eye` | `pw-shot <url> out.png` |
| Which harness or model, and how to open it | `harness-help` | `harness-help find <model>` |
| Model contract and quirks | `model-dossier` | `model-dossier check <model>` |
| Spend and quota meters | `llm-snitch` | `llm-snitch meters` |
| Disposable sandbox computer | `agent-box` | `agent-box create`, `agent-box exec …` |
| Cheap repo exploration | `ck`, `fctx` | `ck --help` |
| Lean-coding mode | `ponytail` | `ponytail project on` |
| Recovered files from the 2026 disk wipe | `dr` | `dr --help` (read-only by default) |

Rules for using them:
- A tool that costs money (ogs, hypersearch, Gemini calls) stops at its guard. Report the guard; never bypass it.
- A tool's error is a failure to report, never evidence that "nothing exists".
- New tools you build go in `~/.local/bin` with a `# name — what it does` first line, then run `script-catalog`.
