/**
 * harness-gates — opencode plugin.
 *
 * 1. `experimental.chat.system.transform` appends core/rules.md to the system prompt of every request.
 *    The file is read per request, so edits apply at once and compaction never drops it.
 * 2. Findings gate: on `session.idle` (the agent ended its turn) it reads
 *    <directory>/.harness-gates/findings.json. While findings are open or blocked it sends the list back
 *    into the session with `client.session.promptAsync`, at most MAX_NUDGES times per user turn.
 *    A user message (any chat.message not sent by this plugin) resets the counter.
 *
 * Env: HARNESS_GATES_RULES=pointer sends a 3-line pointer instead of the full rules;
 *      HARNESS_GATES_MAX_NUDGES=N changes the cap (default 2);
 *      `touch ~/.local/state/harness-gates/opencode-off` silences both parts.
 * Log: ~/.local/state/harness-gates/opencode.log. Errors are logged and swallowed.
 */

import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import { fileURLToPath } from "node:url";

const ROOT = path.resolve(path.dirname(fs.realpathSync(fileURLToPath(import.meta.url))), "../..");
const RULES = path.join(ROOT, "core/rules.md");
const STATE = path.join(os.homedir(), ".local/state/harness-gates");
const LOG = path.join(STATE, "opencode.log");
const OFF = path.join(STATE, "opencode-off");
const TAG = "harness-gates:";
const POINTER =
	"## Working rules (harness-gates)\nRun `gates rules` and follow them. For multi-step work keep `gates goals`; log problems with `gates findings add`; run `gates check` before saying done. Shared CLI tools: `gates toolbelt`.";

const maxNudges = Number.isInteger(Number(process.env.HARNESS_GATES_MAX_NUDGES)) && process.env.HARNESS_GATES_MAX_NUDGES
	? Number(process.env.HARNESS_GATES_MAX_NUDGES)
	: 2;

function log(msg) {
	try {
		fs.mkdirSync(STATE, { recursive: true });
		fs.appendFileSync(LOG, `${new Date().toISOString()} ${msg}\n`);
	} catch {
		// logging must never throw into opencode
	}
}

function openFindings(cwd) {
	const file = path.join(cwd, process.env.HARNESS_GATES_DIR || ".harness-gates", "findings.json");
	if (!fs.existsSync(file)) return [];
	const data = JSON.parse(fs.readFileSync(file, "utf8"));
	return (data.findings ?? []).filter((f) => f.status === "open" || f.status === "blocked");
}

const describe = (f) => `- ${f.id} [${f.severity}/${f.status}] ${f.title}`;

export const HarnessGates = async ({ client, directory }) => {
	const nudges = new Map(); // sessionID -> nudges sent since the last user message
	const awaiting = new Set(); // sessions with a nudge sent whose turn has not started

	log(`loaded directory=${directory} rules=${RULES} maxNudges=${maxNudges}`);

	return {
		"experimental.chat.system.transform": async (_input, output) => {
			try {
				if (fs.existsSync(OFF)) return;
				const text = process.env.HARNESS_GATES_RULES === "pointer" ? POINTER : fs.readFileSync(RULES, "utf8").trim();
				output.system.push(text);
			} catch (e) {
				log(`error=system ${String(e)}`);
				output.system.push(POINTER);
			}
		},

		"chat.message": async ({ sessionID }, output) => {
			try {
				const first = output?.parts?.find((p) => p.type === "text")?.text ?? "";
				if (!first.startsWith(TAG)) nudges.delete(sessionID);
			} catch (e) {
				log(`error=chat.message ${String(e)}`);
			}
		},

		event: async ({ event }) => {
			if (event.type === "session.status") {
				const { sessionID, status } = event.properties;
				if (status?.type === "busy") awaiting.delete(sessionID); // the nudge turn has started
				return;
			}
			if (event.type !== "session.idle") return;
			const sid = event.properties.sessionID;
			if (awaiting.has(sid)) return; // idle seen before the nudge turn started
			try {
				if (fs.existsSync(OFF)) return;
				const session = await client.session.get({ path: { id: sid } });
				if (session?.data?.parentID) return;
				const open = openFindings(directory);
				if (open.length === 0) return;
				const count = nudges.get(sid) ?? 0;
				if (count >= maxNudges) {
					log(`gate=released sid=${sid} open=${open.length} nudges=${count} cwd=${directory}`);
					return;
				}
				nudges.set(sid, count + 1);
				awaiting.add(sid);
				const text = [
					`${TAG} the findings gate is not clean. ${open.length} finding(s) are still open in ${directory}:`,
					...open.slice(0, 10).map(describe),
					"Fixed and checked it: `gates findings resolve --id <ID> --evidence \"…\" --verify-evidence \"…\"`.",
					"The finding is wrong or does not apply: `gates findings reject --id <ID> --reason \"why\"`. Never mark it resolved.",
					"You cannot fix it now: `gates findings block --id <ID> --reason \"what blocks it\"`, and tell the user it remains open.",
					"Do not claim the work is done while findings are open or blocked.",
				].join("\n");
				log(`gate=nudge sid=${sid} n=${count + 1} open=${open.length} cwd=${directory}`);
				const res = await client.session.promptAsync({ path: { id: sid }, body: { parts: [{ type: "text", text }] } });
				log(`gate=prompt-sent sid=${sid} error=${res?.error ? JSON.stringify(res.error).slice(0, 200) : "none"}`);
			} catch (e) {
				awaiting.delete(sid);
				log(`error=session.idle ${String(e)}`);
			}
		},
	};
};

export default { id: "harness-gates", server: HarnessGates };
