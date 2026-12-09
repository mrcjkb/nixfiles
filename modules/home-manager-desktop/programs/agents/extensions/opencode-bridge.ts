import type { ExtensionAPI, ExtensionCommandContext } from "@oh-my-pi/pi-coding-agent";
import { SessionManager } from "@oh-my-pi/pi-coding-agent";
import { Database } from "bun:sqlite";
import os from "node:os";
import path from "node:path";

interface OpenCodeSession {
  id: string;
  title: string;
  directory: string;
  time_updated: number;
}

interface OpenCodeMessage {
  type: string;
  data: string;
}

const databasePath = () =>
  path.join(
    process.env.XDG_DATA_HOME ?? path.join(os.homedir(), ".local", "share"),
    "opencode",
    "opencode.db",
  );

const withDatabase = <T>(read: (db: Database) => T): T => {
  const db = new Database(databasePath(), { readonly: true });
  try {
    return read(db);
  } finally {
    db.close();
  }
};

const listSessions = (directory: string | undefined, limit: number): OpenCodeSession[] =>
  withDatabase(
    (db) =>
      db
        .query(
          "select id, title, directory, time_updated from session_v2 " +
            "where directory = coalesce(?, directory) " +
            "order by time_updated desc limit ?",
        )
        .all(directory ?? null, limit) as OpenCodeSession[],
  );

const listProjectSessions = (cwd: string, limit: number): OpenCodeSession[] => {
  const rows = withDatabase(
    (db) =>
      db
        .query(
          "select id, title, directory, time_updated from session_v2 " +
            "where project_id in (" +
            "select id from project " +
            "where worktree = ? or substr(?, 1, length(worktree) + 1) = worktree || '/'" +
            ") order by time_updated desc limit ?",
        )
        .all(cwd, cwd, limit) as OpenCodeSession[],
  );
  return rows.length > 0 ? rows : listSessions(cwd, limit);
};

const resolveSession = (id: string): OpenCodeSession | undefined =>
  withDatabase(
    (db) =>
      (db
        .query(
          "select id, title, directory, time_updated from session_v2 " +
            "where substr(id, 1, ?) = ? order by time_updated desc limit 1",
        )
        .all(id.length, id) as OpenCodeSession[])[0],
  );

const readMessages = (session: string, limit = -1): OpenCodeMessage[] =>
  withDatabase(
    (db) =>
      (
        db
          .query(
            "select type, data from session_message " +
              "where session_id = ? and type in ('user','assistant') " +
              "order by seq desc limit ?",
          )
          .all(session, limit) as OpenCodeMessage[]
      ).reverse(),
  );

const blockText = (block: any): string => {
  if (!block || typeof block !== "object") return "";
  if (block.type === "text") return block.text ?? "";
  if (block.type !== "tool") return "";
  const input = block.state?.input;
  const output = block.state?.content;
  const renderedInput = input === undefined ? "" : "\n" + JSON.stringify(input);
  const renderedOutput =
    typeof output === "string"
      ? output
      : Array.isArray(output)
        ? output.map(blockText).filter(Boolean).join("\n")
        : "";
  const header = "[tool " + (block.name ?? "unknown") + "]" + renderedInput;
  return renderedOutput ? header + "\n" + renderedOutput : header;
};

const messageText = (type: string, data: any): string => {
  if (type === "user") return typeof data.text === "string" ? data.text : "";
  if (!Array.isArray(data.content)) return "";
  return data.content.map(blockText).filter(Boolean).join("\n\n");
};

const renderSession = (session: OpenCodeSession, rows: OpenCodeMessage[]): string =>
  "# " +
  session.title +
  "\n\n" +
  session.directory +
  "\n\n" +
  rows
    .map((row) => {
      const text = messageText(row.type, JSON.parse(row.data));
      return text.trim() ? "## " + row.type + "\n\n" + text : "";
    })
    .filter(Boolean)
    .join("\n\n");

const usage = {
  input: 0,
  output: 0,
  cacheRead: 0,
  cacheWrite: 0,
  totalTokens: 0,
  cost: { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, total: 0 },
};

const toSessionMessage = (row: OpenCodeMessage) => {
  const data = JSON.parse(row.data);
  const text = messageText(row.type, data);
  if (!text.trim()) return undefined;
  const timestamp = data.time?.created ?? Date.now();
  if (row.type === "user") return { role: "user", content: text, timestamp };
  return {
    role: "assistant",
    api: "openai-completions",
    provider: data.model?.providerID ?? "opencode",
    model: data.model?.id ?? "unknown",
    content: [{ type: "text", text }],
    usage,
    stopReason: "stop",
    timestamp,
  };
};

const importSession = async (
  session: OpenCodeSession,
  rows: OpenCodeMessage[],
  model: string | undefined,
): Promise<string> => {
  const manager = SessionManager.create(session.directory);
  for (const row of rows) {
    const message = toSessionMessage(row);
    if (message) manager.appendMessage(message);
  }
  if (model) manager.appendModelChange(model);
  const file = manager.getSessionFile();
  await manager.close();
  if (!file) throw new Error("Failed to create the session file");
  return file;
};

const loadSession = async (session: OpenCodeSession, ctx: ExtensionCommandContext) => {
  const rows = readMessages(session.id);
  if (rows.length === 0) throw new Error("The opencode session has no messages");
  const model = ctx.model ? ctx.model.provider + "/" + ctx.model.id : undefined;
  const file = await importSession(session, rows, model);
  await ctx.switchSession(file);
  ctx.ui.notify("Imported " + session.title, "info");
};

const pickSession = async (ctx: ExtensionCommandContext) => {
  const rows = listProjectSessions(ctx.cwd, 50);
  if (rows.length === 0) {
    ctx.ui.notify("No opencode sessions in " + ctx.cwd, "info");
    return;
  }
  const byLabel = new Map(rows.map((row) => [row.title + " [" + row.id + "]", row]));
  const selected = await ctx.ui.select("OpenCode session", [...byLabel.keys()]);
  const session = selected ? byLabel.get(selected) : undefined;
  if (session) await loadSession(session, ctx);
};

const listAction = (params: any) => {
  const rows = listSessions(params.directory, params.limit ?? 20);
  const text = rows
    .map((row) => row.id + " | " + row.title + " | " + row.directory)
    .join("\n");
  return {
    content: [{ type: "text", text: text || "No sessions found." }],
    details: { rows },
  };
};

const readAction = (params: any) => {
  if (!params.session) throw new Error("session is required for read");
  const session = resolveSession(params.session);
  if (!session) throw new Error("No opencode session matches " + params.session);
  const rows = readMessages(session.id, params.messages ?? 100);
  return {
    content: [{ type: "text", text: renderSession(session, rows) }],
    details: { session },
  };
};

export default function opencodeBridge(pi: ExtensionAPI) {
  pi.registerTool({
    name: "opencode_sessions",
    label: "OpenCode Sessions",
    description: "List or read sessions stored in the local opencode database.",
    approval: "read",
    parameters: pi.zod.object({
      action: pi.zod.string(),
      session: pi.zod.string().optional(),
      directory: pi.zod.string().optional(),
      limit: pi.zod.number().optional(),
      messages: pi.zod.number().optional(),
    }),
    async execute(_toolCallId, params: any) {
      return params.action === "read" ? readAction(params) : listAction(params);
    },
  });

  pi.registerCommand("import-opencode", {
    description: "Import an opencode session as a new omp session",
    handler: async (args, ctx) => {
      const wanted = args.trim();
      if (!wanted) {
        await pickSession(ctx);
        return;
      }
      const session = resolveSession(wanted);
      if (!session) throw new Error("No opencode session matches " + wanted);
      await loadSession(session, ctx);
    },
  });
}
