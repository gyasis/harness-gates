/**
 * dsh-gates — dsh plugin for harness-gates.
 *
 * 1. Adds the harness-gates working rules (core/rules.md) as a system-prompt section on every step.
 *    The text is read at each assembly, so edits apply at once and compaction never removes it.
 * 2. Findings gate: at `agent/turn-stopping` (the agent is about to end its turn), it reads
 *    <cwd>/.harness-gates/findings.json. While findings are open or blocked, it steers the agent
 *    back with the list, at most `maxNudges` times per turn, then lets the turn end.
 * 3. `/gates [status|check|on|off]` in the web UI and dsh-tui (headless has no command plane).
 *    `off` silences the rules section and the gate for that session.
 *
 * Config (patch row `config:`): rules "full" | "pointer" (default full), maxNudges (default 2).
 * Log: ~/.local/state/harness-gates/dsh.log. Errors are logged and swallowed: a step never breaks.
 */

import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";
import { randomUUID } from "node:crypto";
import { fileURLToPath } from "node:url";

export const name = "harness-gates";
export const inject = ["commands", "systemPrompt"];

const ROOT = path.resolve(path.dirname(fs.realpathSync(fileURLToPath(import.meta.url))), "../..");
const RULES = path.join(ROOT, "core/rules.md");
const STATE = path.join(os.homedir(), ".local/state/harness-gates");
const LOG = path.join(STATE, "dsh.log");
const OFF = path.join(STATE, "dsh-off");
const POINTER =
	"## Working rules (harness-gates)\nRun `gates rules` and follow them. For multi-step work keep `gates goals`; log problems with `gates findings add`; run `gates check` before saying done. Shared CLI tools: `gates toolbelt`.";

function log(msg) {
	try {
		fs.mkdirSync(STATE, { recursive: true });
		fs.appendFileSync(LOG, `${new Date().toISOString()} ${msg}\n`);
	} catch {
		// logging must never throw into dsh
	}
}

const isOff = (id) => id != null && fs.existsSync(path.join(OFF, String(id)));

function setOff(id, off) {
	fs.mkdirSync(OFF, { recursive: true });
	const file = path.join(OFF, String(id));
	if (off) fs.writeFileSync(file, "off\n");
	else fs.rmSync(file, { force: true });
}

function cwdOf(agent) {
	const candidates = [
		["session.header.cwd", agent?.session?.header?.cwd],
		["session.cwd", agent?.session?.cwd],
	];
	for (const [source, value] of candidates) if (typeof value === "string" && value) return { cwd: value, source };
	return { cwd: process.cwd(), source: "process.cwd" };
}

function openFindings(cwd) {
	const file = path.join(cwd, process.env.HARNESS_GATES_DIR || ".harness-gates", "findings.json");
	if (!fs.existsSync(file)) return [];
	const data = JSON.parse(fs.readFileSync(file, "utf8"));
	return (data.findings ?? []).filter((f) => f.status === "open" || f.status === "blocked");
}

const describe = (f) => `- ${f.id} [${f.severity}/${f.status}] ${f.title}`;

export function apply(ctx, config = {}) {
	const mode = config.rules === "pointer" ? "pointer" : "full";
	const maxNudges = Number.isInteger(config.maxNudges) ? config.maxNudges : 2;
	const nudges = new Map();

	ctx.systemPrompt.section({
		name: "harness-gates",
		order: 10140,
		interpolate: false,
		text: (assembly) => {
			try {
				if (isOff(assembly?.agent?.id)) return "";
				if (mode === "pointer") return POINTER;
				return fs.readFileSync(RULES, "utf8").trim();
			} catch (e) {
				log(`error=section ${String(e)}`);
				return POINTER;
			}
		},
	});

	ctx.on("agent/turn-stopping", async ({ agent, turn }) => {
		try {
			if (isOff(agent?.id)) return;
			const { cwd, source } = cwdOf(agent);
			const open = openFindings(cwd);
			if (open.length === 0) return;
			const key = `${agent.id}:${turn?.id ?? turn}`;
			const count = nudges.get(key) ?? 0;
			if (count >= maxNudges) {
				log(`gate=released sid=${agent.id} open=${open.length} nudges=${count} cwd=${cwd}`);
				return;
			}
			nudges.set(key, count + 1);
			if (nudges.size > 500) nudges.delete(nudges.keys().next().value);
			const text = [
				`harness-gates: the findings gate is not clean. ${open.length} finding(s) are still open in ${cwd}:`,
				...open.slice(0, 10).map(describe),
				"Fixed and checked it: `gates findings resolve --id <ID> --evidence \"…\" --verify-evidence \"…\"`.",
				"The finding is wrong or does not apply: `gates findings reject --id <ID> --reason \"why\"`. Never mark it resolved.",
				"You cannot fix it now: `gates findings block --id <ID> --reason \"what blocks it\"`, and tell the user it remains open.",
				"Do not claim the work is done while findings are open or blocked.",
			].join("\n");
			agent.steer(Object.freeze({ id: randomUUID(), role: "user", content: [{ type: "text", text }], source: { kind: "harness-gates" } }));
			log(`gate=nudge sid=${agent.id} n=${count + 1} open=${open.length} cwd=${cwd} cwdFrom=${source}`);
		} catch (e) {
			log(`error=turn-stopping ${String(e)}`);
		}
	});

	ctx.commands.register({
		definitionId: "@local/dsh-harness-gates",
		name: "gates",
		description: "harness-gates rules and findings gate",
		input: { hint: "[status|check|on|off]", attachments: false },
		handler: (invocation) => {
			const agent = invocation.agent;
			const arg = invocation.rawInput.trim().toLowerCase() || "status";
			try {
				if (arg === "on" || arg === "off") {
					setOff(agent.id, arg === "off");
					log(`set sid=${agent.id} ${arg}`);
					return { kind: "success", text: `harness-gates is ${arg} for this session.` };
				}
				if (arg === "status" || arg === "check") {
					const { cwd } = cwdOf(agent);
					const open = openFindings(cwd);
					const state = isOff(agent.id) ? "off" : `on (${mode})`;
					const gate = open.length ? `${open.length} open:\n${open.map(describe).join("\n")}` : "clean";
					return { kind: "success", text: `harness-gates: ${state}. Findings gate in ${cwd}: ${gate}` };
				}
				return { kind: "error", text: "Usage: /gates [status|check|on|off]" };
			} catch (e) {
				log(`error=command ${String(e)}`);
				return { kind: "error", text: `harness-gates: ${String(e)}` };
			}
		},
	});

	log(`loaded mode=${mode} maxNudges=${maxNudges} rules=${RULES}`);
}
