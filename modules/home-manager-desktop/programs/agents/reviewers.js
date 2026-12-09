import { execFileSync } from "node:child_process";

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

const REVIEWERS = [
  ["rules-reviewer", "rules review"],
  ["ponytail-reviewer", "over-engineering review"],
  ["srp-reviewer", "SRP review"],
];

const PROMPT = "Review the current uncommitted changes. Run 'jj diff' or 'git diff'.";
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

const isMutator = (tool, input) => {
  if (MUTATORS.has(tool)) return true;
  if ([...MUTATORS].some((name) => tool.endsWith("_" + name))) return true;
  if (tool.endsWith("serena_repl")) {
    const code = typeof input?.code === "string" ? input.code : "";
    return EDIT_HINTS.test(code);
  }
  return false;
};

const isPlan = (session) =>
  typeof session.agent === "string" && session.agent.toLowerCase().includes("plan");

const hasDiff = (directory) => {
  if (!directory) return false;
  for (const [command, args] of [
    ["jj", ["diff", "--stat"]],
    ["git", ["diff", "HEAD", "--stat"]],
  ]) {
    try {
      const output = execFileSync(command, args, {
        cwd: directory,
        encoding: "utf8",
        stdio: ["ignore", "pipe", "ignore"],
      });
      return output.trim().length > 0;
    } catch {}
  }
  return false;
};

const reviewers = REVIEWERS.map(
  ([agent, description]) => "- agent `" + agent + "`, description `" + description + "`",
).join("\n");

const KICKOFF = [
  "The change is ready for review.",
  "Call the `subagent` tool " + REVIEWERS.length + " times in ONE message (foreground):",
  reviewers,
  "Prompt each with: " + PROMPT,
].join("\n");

export default {
  id: "reviewers",
  async setup(ctx) {
    const dirty = new Set();
    const disabled = new Set();
    const skipNext = new Set();
    const controller = new AbortController();

    await ctx.tool.hook("execute.after", (event) => {
      if (isMutator(event.tool, event.input)) dirty.add(event.sessionID);
    });

    const say = (sessionID, text) =>
      ctx.session
        .synthetic({ sessionID, text, description: "reviewers", resume: false })
        .catch((error) => console.error("[reviewers] " + String(error)));

    await ctx.command.transform((editor) => {
      editor.add({
        name: "reviewers",
        description: "enable or disable reviewers for this session",
        async execute(input) {
          const arg = input.prompt.text.trim().toLowerCase();
          const wanted = { on: true, off: false }[arg];
          const next = wanted ?? disabled.has(input.sessionID);
          if (next) disabled.delete(input.sessionID);
          else disabled.add(input.sessionID);
          await say(input.sessionID, "Reviewers " + (next ? "on" : "off") + " for this session.");
        },
      });
    });

    const review = async (sessionID) => {
      if (skipNext.delete(sessionID)) {
        dirty.delete(sessionID);
        return;
      }
      if (disabled.has(sessionID)) return;
      if (!dirty.delete(sessionID)) return;
      const session = await ctx.session.get({ sessionID });
      if (session.parentID) return;
      if (isPlan(session)) return;
      if (session.location?.directory !== ctx.location?.directory) return;
      if (!hasDiff(session.location?.directory)) return;
      await ctx.session
        .synthetic({ sessionID, text: KICKOFF, description: "review request" })
        .then(() => skipNext.add(sessionID))
        .catch((error) => console.error("[reviewers] " + String(error)));
    };

    void (async () => {
      try {
        for await (const event of ctx.event.subscribe({ signal: controller.signal })) {
          const type = event.type;
          if (type !== "session.idle" && type !== "session.execution.succeeded") continue;
          const sessionID = event.data?.sessionID ?? event.sessionID;
          if (sessionID) await review(sessionID);
        }
      } catch (error) {
        if (!controller.signal.aborted) console.error("[reviewers] " + String(error));
      }
    })();

    return () => controller.abort();
  },
};
