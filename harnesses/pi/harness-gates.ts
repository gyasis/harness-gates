/**
 * harness-gates — extension for pi and omp (one file, mounted in both).
 *
 * 1. before_agent_start appends core/rules.md to the system prompt of every run (pi: string,
 *    omp: string[]), so compaction never removes the rules. The text is read per run.
 * 2. Findings gate: when the agent is about to end its turn, read
 *    <cwd>/.harness-gates/findings.json. While findings are open or blocked, send the agent back
 *    with the list, at most MAX_NUDGES times per run, then let the turn end.
 *    pi: `agent_before_settle` returns a continuation with a custom message entry.
 *    omp: `agent_end` calls pi.sendUserMessage(text) (omp has no before-settle event).
 * 3. `/gates [status|on|off]` toggles the rules and the gate for the session.
 *
 * Log: ~/.local/state/harness-gates/<pi|omp>.log. Errors are logged and swallowed.
 */

import * as fs from "node:fs";
import * as os from "node:os";
import * as path from "node:path";

const ROOT = path.resolve(path.dirname(fs.realpathSync(new URL(import.meta.url).pathname)), "../..");
const RULES = path.join(ROOT, "core/rules.md");
const STATE = path.join(os.homedir(), ".local/state/harness-gates");
const IS_OMP = process.env.HARNESS_GATES_HARNESS === "omp" || path.basename(process.execPath) === "omp";
const NAME = IS_OMP ? "omp" : "pi";
const LOG = path.join(STATE, `${NAME}.log`);
const ENTRY = "harness-gates";
const MAX_NUDGES = Number(process.env.HARNESS_GATES_MAX_NUDGES ?? 2);
const POINTER =
	"## Working rules (harness-gates)\nRun `gates rules` and follow them. For multi-step work keep `gates goals`; log problems with `gates findings add`; run `gates check` before saying done. Shared CLI tools: `gates toolbelt`.";

function log(msg: string): void {
	try {
		fs.mkdirSync(STATE, { recursive: true });
		fs.appendFileSync(LOG, `${new Date().toISOString()} ${msg}\n`);
	} catch {
		// logging must never throw into the harness
	}
}

function rules(): string {
	try {
		return fs.readFileSync(RULES, "utf8").trim();
	} catch (e) {
		log(`error=rules-unreadable ${String(e)}`);
		return POINTER;
	}
}

function openFindings(cwd: string): any[] {
	const file = path.join(cwd, process.env.HARNESS_GATES_DIR || ".harness-gates", "findings.json");
	if (!fs.existsSync(file)) return [];
	const data = JSON.parse(fs.readFileSync(file, "utf8"));
	return (data.findings ?? []).filter((f: any) => f.status === "open" || f.status === "blocked");
}

const describe = (f: any) => `- ${f.id} [${f.severity}/${f.status}] ${f.title}`;

function nudgeText(open: any[], cwd: string): string {
	return [
		`harness-gates: the findings gate is not clean. ${open.length} finding(s) are still open in ${cwd}:`,
		...open.slice(0, 10).map(describe),
		'Fixed and checked it: `gates findings resolve --id <ID> --evidence "…" --verify-evidence "…"`.',
		'The finding is wrong or does not apply: `gates findings reject --id <ID> --reason "why"`. Never mark it resolved.',
		'You cannot fix it now: `gates findings block --id <ID> --reason "what blocks it"`, and tell the user it remains open.',
		"Do not claim the work is done while findings are open or blocked.",
	].join("\n");
}

export default function harnessGates(pi: any) {
	let off = false;
	let nudges = 0; // nudges sent since the last real user prompt

	pi.on("session_start", (_event: any, ctx: any) => {
		try {
			const branch: any[] = ctx?.sessionManager?.getBranch?.() ?? [];
			const last = branch.filter((e) => e?.type === "custom" && e?.customType === ENTRY).pop();
			off = last?.data?.off === true;
		} catch (e) {
			log(`error=restore ${String(e)}`);
		}
	});

	pi.registerCommand("gates", {
		description: "harness-gates rules and findings gate: /gates [status|on|off]",
		handler: async (args: string, ctx: any) => {
			const say = (t: string) => (ctx?.ui?.notify ? ctx.ui.notify(t, "info") : console.log(t));
			const arg = (args || "").trim().toLowerCase() || "status";
			try {
				if (arg === "on" || arg === "off") {
					off = arg === "off";
					pi.appendEntry(ENTRY, { off });
					log(`set ${arg}`);
					return say(`harness-gates is ${arg} for this session.`);
				}
				if (arg === "status") {
					const cwd = ctx?.cwd ?? process.cwd();
					const open = openFindings(cwd);
					return say(`harness-gates: ${off ? "off" : "on"}. Findings in ${cwd}: ${open.length ? `${open.length} open\n${open.map(describe).join("\n")}` : "clean"}`);
				}
				say("usage: /gates [status|on|off]");
			} catch (e) {
				log(`error=command ${String(e)}`);
			}
		},
	});

	pi.on("before_agent_start", (event: any) => {
		try {
			if (off) return;
			const text = rules();
			const sp = event?.systemPrompt;
			// Idempotent: a harness may run this handler again on its own output.
			if ((Array.isArray(sp) ? sp.join("\n") : String(sp ?? "")).includes(text)) return;
			if (Array.isArray(sp)) return { systemPrompt: [...sp, text] };
			if (typeof sp === "string") return { systemPrompt: `${sp}\n\n${text}` };
			log("error=no-system-prompt-in-event");
		} catch (e) {
			log(`error=inject ${String(e)}`);
		}
	});

	// A new user prompt starts a fresh nudge budget.
	pi.on("input", () => {
		nudges = 0;
	});

	const gate = (ctx: any): string | undefined => {
		if (off) return undefined;
		const cwd = ctx?.cwd ?? process.cwd();
		const open = openFindings(cwd);
		if (open.length === 0) return undefined;
		if (nudges >= MAX_NUDGES) {
			log(`gate=released open=${open.length} nudges=${nudges} cwd=${cwd}`);
			return undefined;
		}
		nudges += 1;
		log(`gate=nudge n=${nudges} open=${open.length} cwd=${cwd}`);
		return nudgeText(open, cwd);
	};

	if (!IS_OMP) {
		pi.on("agent_before_settle", (event: any, ctx: any) => {
			try {
				if (event?.outcome && event.outcome !== "completed") return;
				const text = gate(ctx);
				if (!text) return;
				return {
					entries: [...(event.entries ?? []), { type: "custom_message", customType: ENTRY, content: text, display: true }],
					continue: true,
				};
			} catch (e) {
				log(`error=before_settle ${String(e)}`);
			}
		});
	} else {
		pi.on("agent_end", (_event: any, ctx: any) => {
			try {
				const text = gate(ctx);
				if (text) pi.sendUserMessage(text, { deliverAs: "followUp" });
			} catch (e) {
				log(`error=agent_end ${String(e)}`);
			}
		});
	}

	log(`loaded harness=${NAME} maxNudges=${MAX_NUDGES} rules=${RULES}`);
}
