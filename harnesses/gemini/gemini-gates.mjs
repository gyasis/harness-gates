#!/usr/bin/env node
/**
 * gemini-gates — Gemini CLI AfterAgent hook for harness-gates.
 *
 * Fires once per turn after the model's final response. While <cwd>/.harness-gates/findings.json has
 * open or blocked findings it prints {"decision":"deny","reason":...}; Gemini sends the reason to the
 * agent as a new prompt and retries. It nudges at most MAX (2) times per turn, then lets the turn end.
 * A turn's first stop arrives with stop_hook_active=false, which resets the counter.
 * Errors are logged to ~/.local/state/harness-gates/gemini.log and swallowed (exit 0, no output).
 * Disable for a shell with HARNESS_GATES_OFF=1.
 */
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

const MAX = 2;
const STATE = path.join(os.homedir(), ".local/state/harness-gates");
const LOG = path.join(STATE, "gemini.log");

function log(msg) {
	try {
		fs.mkdirSync(STATE, { recursive: true });
		fs.appendFileSync(LOG, `${new Date().toISOString()} ${msg}\n`);
	} catch {
		// logging must never throw into gemini
	}
}

function openFindings(cwd) {
	const file = path.join(cwd, process.env.HARNESS_GATES_DIR || ".harness-gates", "findings.json");
	if (!fs.existsSync(file)) return [];
	const data = JSON.parse(fs.readFileSync(file, "utf8"));
	return (data.findings ?? []).filter((f) => f.status === "open" || f.status === "blocked");
}

function nudgeCount(sid, active) {
	const dir = path.join(STATE, "gemini-nudges");
	const file = path.join(dir, String(sid).replace(/[^\w-]/g, "_"));
	let n = 0;
	if (active) {
		try {
			n = Number(fs.readFileSync(file, "utf8")) || 0;
		} catch {
			n = 0;
		}
	}
	return { n, save: (v) => { fs.mkdirSync(dir, { recursive: true }); fs.writeFileSync(file, String(v)); } };
}

try {
	if (process.env.HARNESS_GATES_OFF) process.exit(0);
	const input = JSON.parse(fs.readFileSync(0, "utf8"));
	const cwd = input.cwd || process.cwd();
	const sid = input.session_id || "nosession";
	const counter = nudgeCount(sid, input.stop_hook_active === true);
	const open = openFindings(cwd);
	if (open.length === 0) {
		counter.save(0);
		process.exit(0);
	}
	if (counter.n >= MAX) {
		log(`gate=released sid=${sid} open=${open.length} nudges=${counter.n} cwd=${cwd}`);
		counter.save(0);
		process.exit(0);
	}
	counter.save(counter.n + 1);
	const reason = [
		`harness-gates: the findings gate is not clean. ${open.length} finding(s) are still open in ${cwd}:`,
		...open.slice(0, 10).map((f) => `- ${f.id} [${f.severity}/${f.status}] ${f.title}`),
		"Fixed and checked it: `gates findings resolve --id <ID> --evidence \"…\" --verify-evidence \"…\"`.",
		"The finding is wrong or does not apply: `gates findings reject --id <ID> --reason \"why\"`. Never mark it resolved.",
		"You cannot fix it now: `gates findings block --id <ID> --reason \"what blocks it\"`, and tell the user it remains open.",
		"Do not claim the work is done while findings are open or blocked.",
	].join("\n");
	log(`gate=nudge sid=${sid} n=${counter.n + 1} open=${open.length} cwd=${cwd}`);
	process.stdout.write(JSON.stringify({ decision: "deny", reason }));
} catch (e) {
	log(`error=after-agent ${String(e)}`);
}
