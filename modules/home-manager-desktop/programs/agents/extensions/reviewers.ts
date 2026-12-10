import type { ExtensionAPI, ExtensionContext } from "@oh-my-pi/pi-coding-agent";
import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const MUTATOR_SUFFIXES = [
  "edit",
  "write",
  "ast_edit",
  "replace_symbol_body",
  "insert_after_symbol",
  "insert_before_symbol",
  "replace_content",
  "replace_in_files",
  "rename_symbol",
  "safe_delete_symbol",
];

const isMutator = (toolName: string) =>
  MUTATOR_SUFFIXES.some((suffix) => toolName === suffix || toolName.endsWith("_" + suffix));

const RULES_FILE = join(homedir(), ".omp/agent/RULES.md");
const DEBOUNCE_MS = 1000;
const DIFF_LIMIT = 24000;

const clip = (text: string) =>
  text.length > DIFF_LIMIT ? text.slice(0, DIFF_LIMIT) : text;

const rulesPrompt = (rules: string) => `You are reviewing a diff against project rules.
Report only violations of these rules, in current code, one line each:
<file>:L<line>: <rule>: <violation>. <fix>.
If none, reply "Rules OK." No prose, no style preferences.

RULES:
${rules}`;

const ponytailPrompt = () => `You are reviewing a diff for over-engineering only.
One line per finding: L<line>: <tag> <what>. <replacement>.
Tags: delete, stdlib, native, yagni, shrink.
End with: net: -<N> lines possible.
If nothing to cut, reply "Lean already. Ship."
No prose. At most 6 findings. Line numbers refer to the diff.`;

const srpPrompt = () =>
  `You are reviewing a diff for Single Responsibility Principle violations only.
A function should do one thing; a unit should have one reason to change.
One line per violation: <file>: <unit>: <concerns>. <split>.
If none, reply "SRP OK." No prose.`;

const PROMPTS = [rulesPrompt, ponytailPrompt, srpPrompt];
const HEADER = "[automated review — not the user]\n";

const sessionID = (ctx: ExtensionContext) => ctx.sessionManager.getSessionId();

const diffText = async (pi: ExtensionAPI, cwd: string) => {
  for (const [command, args] of [
    ["jj", ["diff"]],
    ["git", ["diff", "HEAD"]],
  ]) {
    try {
      const result = await pi.exec(command, args, { cwd });
      if (result.code === 0 && result.stdout.trim()) return result.stdout;
    } catch {}
  }
  return "";
};

type State = {
  ctx?: ExtensionContext;
  timer?: ReturnType<typeof setTimeout>;
  running: boolean;
  pending: boolean;
  hash: string;
  disabled: boolean;
};

export default function reviewers(pi: ExtensionAPI) {
  const states = new Map<string, State>();

  function state(id: string): State {
    let s = states.get(id);
    if (!s) {
      s = { running: false, pending: false, hash: "", disabled: false };
      states.set(id, s);
    }
    return s;
  }

  function schedule(id: string) {
    const s = state(id);
    if (s.disabled || !s.ctx) return;
    if (s.timer) clearTimeout(s.timer);
    s.timer = setTimeout(() => {
      s.timer = undefined;
      void run(id);
    }, DEBOUNCE_MS);
  }

  async function candidate(ctx: ExtensionContext, id: string) {
    if (ctx.sessionModes && ctx.sessionModes.getState().plan.status !== "inactive") return null;
    const text = await diffText(pi, ctx.cwd);
    if (!text.trim()) return null;
    const hash = createHash("sha1").update(text).digest("hex");
    if (hash === state(id).hash) return null;
    return { rules: readFileSync(RULES_FILE, "utf8"), diff: clip(text), hash };
  }

  async function review(ctx: ExtensionContext, rules: string, diff: string) {
    const runTurn = ctx.runEphemeralTurn?.bind(ctx);
    if (!runTurn) return "";
    const results = await Promise.all(
      PROMPTS.map((build) =>
        runTurn({ promptText: build(rules) + "\n\nDIFF:\n" + diff, tools: false }),
      ),
    );
    return results
      .map((result) => result.replyText.trim())
      .filter(Boolean)
      .join("\n\n");
  }

  async function run(id: string) {
    const s = state(id);
    if (!s.ctx) return;
    if (s.disabled) return;
    if (s.running) {
      s.pending = true;
      return;
    }
    s.running = true;
    try {
      const current = s.ctx;
      const found = await candidate(current, id);
      if (!found) return;
      const body = await review(current, found.rules, found.diff);
      if (s.pending) return;
      if (!body) return;
      const message = { customType: "reviewers", content: HEADER + body, display: true };
      pi.sendMessage(message, {
        deliverAs: current.isIdle() ? "nextTurn" : "aside",
        triggerTurn: false,
      });
      s.hash = found.hash;
    } catch (error) {
      console.error("[reviewers] " + String(error));
    } finally {
      s.running = false;
      if (s.pending) {
        s.pending = false;
        schedule(id);
      }
    }
  }

  pi.on("tool_execution_end", (event, ctx) => {
    if (ctx.agent.kind !== "main") return;
    if (!isMutator(event.toolName)) return;
    const id = sessionID(ctx);
    state(id).ctx = ctx;
    schedule(id);
  });

  pi.registerCommand("reviewers", {
    description: "enable or disable live reviewers for this session",
    handler: (args, ctx) => {
      const s = state(sessionID(ctx));
      const argument = args.trim().toLowerCase();
      const wanted = argument === "on" ? true : argument === "off" ? false : undefined;
      const next = wanted ?? s.disabled;
      s.disabled = !next;
      ctx.ui.notify("Live reviewers " + (next ? "on" : "off") + " for this session.", "info");
    },
  });
}
