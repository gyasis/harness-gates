#!/usr/bin/env node
// harness-gates stop hook for penguin: runs when a Task ends. It reads the workspace's
// .harness-gates/findings.json; while findings are open or blocked it answers `continue` with the
// list, so the agent returns to work instead of ending its turn. After MAX_NUDGES consecutive
// nudges in one turn it stays silent and lets the Task end.
//
// stdin:  { "hook": "stop", "session_id", "trace_path" }
// stdout: nothing (no opinion) or { "decision": "continue", "input", "reason", "output" }
// Every failure is logged and swallowed: the hook never breaks a penguin turn.
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const MAX_NUDGES = Number.parseInt(process.env.HARNESS_GATES_MAX_NUDGES ?? "", 10) || 2;
const PREFIX = "harness-gates:";
const STATE = path.join(os.homedir(), ".local/state/harness-gates");
const LOG = path.join(STATE, "penguin.log");

function log(msg) {
  try {
    fs.mkdirSync(STATE, { recursive: true });
    fs.appendFileSync(LOG, `${new Date().toISOString()} ${msg}\n`);
  } catch {
    // logging must never throw into penguin
  }
}

function readTrace(file) {
  return fs
    .readFileSync(file, "utf8")
    .split("\n")
    .filter(Boolean)
    .map((line) => {
      try {
        return JSON.parse(line);
      } catch {
        return null;
      }
    })
    .filter(Boolean);
}

const isUserText = (r) => r.type === "model_msg" && r.payload?.role === "user" && r.payload?.type === "text";

// Consecutive harness-gates nudges after the last message the user (or another sender) wrote.
function nudgesThisTurn(records) {
  let n = 0;
  for (let i = records.length - 1; i >= 0; i--) {
    const r = records[i];
    if (!isUserText(r)) continue;
    if (String(r.payload.text ?? "").startsWith(PREFIX)) n++;
    else break;
  }
  return n;
}

function openFindings(workspace) {
  const file = path.join(workspace, process.env.HARNESS_GATES_DIR || ".harness-gates", "findings.json");
  if (!fs.existsSync(file)) return [];
  const data = JSON.parse(fs.readFileSync(file, "utf8"));
  return (data.findings ?? []).filter((f) => f.status === "open" || f.status === "blocked");
}

try {
  const input = JSON.parse(fs.readFileSync(0, "utf8") || "{}");
  const sid = String(input.session_id || "");
  const tracePath = typeof input.trace_path === "string" ? input.trace_path : "";
  if (!sid || !tracePath) process.exit(0);
  const records = readTrace(tracePath);
  const workspace = records.find((r) => r.type === "session_meta")?.payload?.workspace;
  if (typeof workspace !== "string" || !workspace) {
    log(`error=no-workspace sid=${sid}`);
    process.exit(0);
  }
  const open = openFindings(workspace);
  if (open.length === 0) process.exit(0);
  const count = nudgesThisTurn(records);
  if (count >= MAX_NUDGES) {
    log(`gate=released sid=${sid} open=${open.length} nudges=${count} workspace=${workspace}`);
    process.exit(0);
  }
  const text = [
    `${PREFIX} the findings gate is not clean. ${open.length} finding(s) are still open in ${workspace}:`,
    ...open.slice(0, 10).map((f) => `- ${f.id} [${f.severity}/${f.status}] ${f.title}`),
    'Fixed and checked it: `gates findings resolve --id <ID> --evidence "…" --verify-evidence "…"`.',
    'The finding is wrong or does not apply: `gates findings reject --id <ID> --reason "why"`. Never mark it resolved.',
    'You cannot fix it now: `gates findings block --id <ID> --reason "what blocks it"`, and tell the user it remains open.',
    "Do not claim the work is done while findings are open or blocked.",
  ].join("\n");
  process.stdout.write(
    `${JSON.stringify({
      decision: "continue",
      input: text,
      reason: `${open.length} open finding(s), nudge ${count + 1}/${MAX_NUDGES}`,
      output: { open: open.length, nudge: count + 1 },
    })}\n`,
  );
  log(`gate=nudge sid=${sid} n=${count + 1} open=${open.length} workspace=${workspace}`);
} catch (e) {
  log(`error=stop ${String(e)}`);
}
