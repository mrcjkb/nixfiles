import type { ExtensionAPI, ExtensionContext } from "@oh-my-pi/pi-coding-agent";

const REVIEWERS = [
  { agent: "rules-reviewer", description: "review the change against the context rules" },
  { agent: "ponytail-reviewer", description: "review the change for over-engineering" },
  { agent: "srp-reviewer", description: "review the change for SRP violations" },
];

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

const PROMPT = "Review the current uncommitted changes. Run 'jj diff' or 'git diff'.";

const KICKOFF = [
  "The change is ready for review.",
  "Call the `task` tool once with these three tasks:",
  ...REVIEWERS.map(({ agent, description }) => "- agent `" + agent + "`: " + description),
  "Give every task this assignment: " + PROMPT,
  'Set solutionSpace to "Review findings only; the change is uncommitted."',
].join("\n");

const sessionID = (ctx: ExtensionContext) => ctx.sessionManager.getSessionId();

const hasDiff = async (pi: ExtensionAPI, cwd: string): Promise<boolean> => {
  const commands: Array<[string, string[]]> = [
    ["jj", ["diff", "--stat"]],
    ["git", ["diff", "HEAD", "--stat"]],
  ];
  for (const [command, args] of commands) {
    try {
      const result = await pi.exec(command, args, { cwd });
      if (result.code === 0) return result.stdout.trim().length > 0;
    } catch {}
  }
  return false;
};

export default function reviewers(pi: ExtensionAPI) {
  const dirty = new Set<string>();
  const disabled = new Set<string>();
  const skipNext = new Set<string>();

  pi.on("tool_execution_end", (event, ctx) => {
    if (ctx.agent.kind !== "main") return;
    if (isMutator(event.toolName)) dirty.add(sessionID(ctx));
  });

  pi.on("agent_end", async (_event, ctx) => {
    if (ctx.agent.kind !== "main") return;
    const id = sessionID(ctx);
    if (skipNext.delete(id)) {
      dirty.delete(id);
      return;
    }
    if (disabled.has(id)) return;
    if (!dirty.delete(id)) return;
    if (ctx.sessionModes && ctx.sessionModes.getState().plan.status !== "inactive") return;
    if (!(await hasDiff(pi, ctx.cwd))) return;
    pi.sendMessage(
      { customType: "reviewers", content: KICKOFF, display: true },
      { deliverAs: "nextTurn", triggerTurn: true },
    );
    skipNext.add(id);
  });

  pi.registerCommand("reviewers", {
    description: "enable or disable reviewers for this session",
    handler: (args, ctx) => {
      const id = sessionID(ctx);
      const argument = args.trim().toLowerCase();
      const wanted = argument === "on" ? true : argument === "off" ? false : undefined;
      const next = wanted ?? !disabled.has(id);
      if (next) disabled.delete(id);
      else disabled.add(id);
      ctx.ui.notify("Reviewers " + (next ? "on" : "off") + " for this session.", "info");
    },
  });
}
