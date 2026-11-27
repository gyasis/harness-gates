---
name: harness-gates
description: Evidence gates for any coding agent. Use for multi-step, risky or review-sensitive work, before saying "done", when a check failed, or when you need to know which shared CLI tools exist. Gives the working rules (`gates rules`), a goal ledger, a findings gate (`gates check`) and the shared toolbelt (`gates toolbelt`).
---

# harness-gates

The same discipline in every harness: inspect first, track goals with evidence, log problems, and
don't call work done until `gates check` passes. `gates` is a plain CLI on PATH, so it works from any
shell tool.

## Start
```bash
gates rules       # the working rules: read them once per session
gates toolbelt    # shared CLIs (search, credentials, web, screenshots, plans, models)
```

## Multi-step work (3+ dependent steps)
```bash
gates goals create --brief "<task>" --goal "inspect::Find current behaviour" --goal "change::Make the fix" --goal "verify::Run the tests"
gates goals next
gates goals checkpoint --id G001 --status complete --evidence "<output or file you actually saw>"
```

## Problems found along the way
```bash
gates findings add --title "<problem>" --evidence "<what showed it>" --severity high
gates findings resolve --id F001 --evidence "<what changed>" --verify-evidence "<how you checked it>"   # fixed AND checked
gates findings reject  --id F001 --reason   "<why it is wrong or does not apply>"                     # never "resolve" these
gates findings block   --id F001 --reason   "<what blocks it>"                                        # still counts as open
```

## Before saying done
```bash
gates check          # exit 0 = clean; exit 1 lists open findings and unfinished goals
gates check --json   # the same, for scripts
```
If it fails, keep working, or tell the user exactly what remains open. Never report done over a failed check.

## Make a repo use it in every harness
`gates project on` adds a short pointer block to `./AGENTS.md`, which every harness loads at start and
after compaction. `gates project off` removes exactly that block.

State is in `./.harness-gates/` (goals.json, findings.json, ledger.jsonl). Keep it out of git.
