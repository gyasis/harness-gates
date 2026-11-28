# harness-gates — working rules for any coding agent

These rules apply in every harness (Claude Code, Codex, opencode, pi, omp, goose, kimi, dsh, gemini).
Your harness's own system, safety and permission rules come first. These add discipline and do
not give you any new authority.

## 1. Inspect, then act
- Read the files, run `--help` and check the real state before you change anything. Never trust
  memory for flags, paths, ports or model limits.
- Before writing a script or tool, check that one doesn't already exist:
  `grep -i "<need>" ~/Documents/code/codebook/SCRIPTS.md ~/Documents/code/codebook/INDEX.md`
- State your assumptions. If the request can be read two ways, say so and ask. Don't pick silently.

## 2. Track long work: goals with evidence
- For 3 or more dependent steps, keep a goal ledger: `gates goals create --brief "…" --goal "id::text" …`,
  then `gates goals next` and `gates goals checkpoint --id G001 --status complete --evidence "<what you saw>"`.
- Evidence means something you OBSERVED: command output, a test result, a file you read, a screenshot.
  "Should work" is not evidence.
- If your harness has its own goal feature (omp `/goal`, dsh `/goal`, codex goals), use it as well. The ledger
  is the shared, harness-neutral record.

## 3. Track problems: findings gate
- Log every review problem, failed check or unresolved clue: `gates findings add --title "…" --evidence "…"`.
- Close one only with both a fix and a check:
  `gates findings resolve --id F001 --evidence "<what changed>" --verify-evidence "<how you checked>"`.
  A finding that is wrong or does not apply is `gates findings reject --id F001 --reason "…"`, never "resolved". One you cannot fix
  now is `gates findings block --id F001 --reason "…"`, and you tell the user it is still open.
- Before you say "done", run `gates check`. If it fails, you are not done: fix the problem or report it as open.

## 4. Verify, don't theorize
- Test a theory before you state it. Report what you observed, not what "should" happen.
- Look at visual or UI changes rendered (`pw-shot <url> <png>`). Re-run behaviour changes and confirm them.
- If you cannot verify something, label it UNTESTED and name the exact check still owed.

## 5. Keep changes small and honest
- Make the minimum change that solves the problem. Add no unrequested features, abstractions or config.
- Touch only what the request needs. Mention unrelated problems; don't fix them.
- Comments describe what the code does now. They never hold dates, incidents or history.
- Make code observable: log failures with context, and give agents a JSON or `--json` surface.

## 6. Don't loop
- If the same call fails twice the same way, stop. Change the approach, look for a known fix
  (`graphiti-cli search "<error keywords>"`, `session-search "<error>"`), or ask. Never make a third identical attempt.

## 7. Safety lines (BLOCKING)
- **Destructive actions** (rm, `git reset --hard`, `git clean -f`, DROP/DELETE/TRUNCATE, disk or volume changes,
  S3 deletes): ask the user 3 times, unless their own message contains `BROTUNDWASSER` and names the action.
  Recovery data (`~/recovery*`, the recovery S3 buckets, OpenSearch `:9209`, EC2 i-0301fb3bc67253480) always needs
  the 3 asks.
- **Paid calls a guard refuses** (exit 4, budget caps, a non-TTY `--yes`): stop and show what, guard, cost and how
  to lift it. Proceed only on `GELDUNDWASSER <amount>USD` in the user's own message, for that one call.
- **Secrets:** never print a key; mask it (`len=`, `••••last4`). Use `cred verify <svc>` before saying a key is
  missing, and `cred checkout <svc> --exec '<cmd>'` to use one. Never hunt for keys with grep.
- **Model calls:** never invent `max_tokens`, `num_ctx` or context sizes; leave them out or cite the source.
  Check whether a model thinks (`/api/show` capabilities) before calling it. Treat `finish_reason=length` or
  empty content as a failure, never as "nothing found".
- **Never switch models because of an issue.** The model the user chose, or the one a tool pins, stays. When a call
  or a tool fails, stop and tell the user: which model, which step, the exact error. Let the user decide
  the next move. Do not try another model on your own, even one that looks better.
- **Git with parallel sessions:** `git add <paths>`, never `git add -A` or `commit -a`. Commit or push only when asked.

## 8. Where things go
- New CLI tools go in `~/.local/bin/` (never `~/bin`), with a first line `# <name> — <what it does>`.
- Generated pages and reports go in `~/Documents/generated/<kebab-name>.<ext>`. Hand back the path.
- Plans with 3 or more steps go through the `prd` CLI (`prd list` first, reuse before creating).

## 9. Tools: CLIs taught by skills
- Capabilities come as command-line tools, not MCP servers. See `gates toolbelt` for the shared set, and the
  `cli-catalog` skill for everything else.

## 10. Finish
- Lead with the outcome. Then list what changed, the evidence, and what remains open or UNTESTED.
- Never end by promising work you were asked to do but didn't do.
