import { createHash } from "node:crypto";
import { readFileSync } from "node:fs";
import { homedir } from "node:os";
import { join } from "node:path";

const MUTATORS = new Set([
  "edit",
  "write",
  "patch",
  "multiedit",
  "serena_replace_symbol_body",
  "serena_insert_after_symbol",
  "serena_insert_before_symbol",
  "serena_replace_content",
  "serena_replace_in_files",
  "serena_rename_symbol",
  "serena_safe_delete_symbol",
]);

const EDIT_HINTS = new RegExp(
  [
    "\\bs\\.edit\\s*\\.",
    "replace_content",
    "replace_symbol_body",
    "insert_after_symbol",
    "insert_before_symbol",
    "replace_in_files",
    "rename_symbol",
    "safe_delete_symbol",
  ].join("|"),
);

const RULES_FILE = join(homedir(), ".config/opencode/AGENTS.md");
const DEBOUNCE_MS = 1000;
const DIFF_LIMIT = 24000;

const isMutator = (tool, input) => {
  if (MUTATORS.has(tool)) return true;
  if ([...MUTATORS].some((name) => tool.endsWith("_" + name))) return true;
  if (tool.endsWith("serena_repl")) {
    const code = typeof input?.code === "string" ? input.code : "";
    return EDIT_HINTS.test(code);
  }
  return false;
};

const clip = (text) => (text.length > DIFF_LIMIT ? text.slice(0, DIFF_LIMIT) : text);

const rulesPrompt = (rules) => `You are reviewing a diff against project rules.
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

export default {
  id: "reviewers",
  async setup(ctx) {
    const states = new Map();

    const state = (sessionID) => {
      let s = states.get(sessionID);
      if (!s) {
        s = { running: false, pending: false, hash: "", disabled: false, timer: undefined };
        states.set(sessionID, s);
      }
      return s;
    };

    const diffText = async () => {
      const files = await ctx.vcs.diff({
        location: { directory: ctx.location.directory },
        mode: "working",
        context: 3,
      });
      return files.map((file) => file.patch ?? "").join("\n");
    };

    const schedule = (sessionID) => {
      const s = state(sessionID);
      if (s.disabled) return;
      if (s.timer) clearTimeout(s.timer);
      s.timer = setTimeout(() => {
        s.timer = undefined;
        void run(sessionID);
      }, DEBOUNCE_MS);
    };

    const candidate = async (sessionID) => {
      if (typeof ctx.vcs?.diff !== "function") return null;
      const session = await ctx.session.get({ sessionID });
      if (session.parentID) return null;
      const agent = typeof session.agent === "string" ? session.agent.toLowerCase() : "";
      if (agent.includes("plan")) return null;
      if (session.location?.directory !== ctx.location?.directory) return null;
      const text = await diffText();
      if (!text.trim()) return null;
      const hash = createHash("sha1").update(text).digest("hex");
      if (hash === state(sessionID).hash) return null;
      return { rules: readFileSync(RULES_FILE, "utf8"), diff: clip(text), hash };
    };

    const review = async (rules, diff) => {
      const generate = ctx.experimental?.generate?.text;
      if (typeof generate !== "function") return "";
      const reports = await Promise.all(
        PROMPTS.map((build) => generate({ prompt: build(rules) + "\n\nDIFF:\n" + diff })),
      );
      return reports
        .map((report) => String(report?.text ?? "").trim())
        .filter(Boolean)
        .join("\n\n");
    };

    const run = async (sessionID) => {
      const s = state(sessionID);
      if (s.disabled) return;
      if (s.running) {
        s.pending = true;
        return;
      }
      s.running = true;
      try {
        const found = await candidate(sessionID);
        if (!found) return;
        const body = await review(found.rules, found.diff);
        if (s.pending) return;
        if (!body) return;
        await ctx.session.synthetic({
          sessionID,
          text: HEADER + body,
          description: "review",
          delivery: "steer",
          resume: false,
        });
        s.hash = found.hash;
      } catch (error) {
        console.error("[reviewers] " + String(error));
      } finally {
        s.running = false;
        if (s.pending) {
          s.pending = false;
          schedule(sessionID);
        }
      }
    };

    await ctx.tool.hook("execute.after", (event) => {
      if (!isMutator(event.tool, event.input)) return;
      schedule(event.sessionID);
    });

    await ctx.command.transform((editor) => {
      editor.add({
        name: "reviewers",
        description: "enable or disable live reviewers for this session",
        async execute(input) {
          const s = state(input.sessionID);
          const arg = input.prompt.text.trim().toLowerCase();
          const wanted = { on: true, off: false }[arg];
          const next = wanted ?? s.disabled;
          s.disabled = !next;
          await ctx.session
            .synthetic({
              sessionID: input.sessionID,
              text: "Live reviewers " + (next ? "on" : "off") + " for this session.",
              description: "reviewers",
              resume: false,
            })
            .catch((error) => console.error("[reviewers] " + String(error)));
        },
      });
    });

    return () => {
      for (const s of states.values()) {
        if (s.timer) clearTimeout(s.timer);
      }
    };
  },
};
