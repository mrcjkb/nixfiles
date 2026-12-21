import { createReadStream } from "node:fs";
import { stat } from "node:fs/promises";
import { createServer } from "node:http";
import { extname, resolve, sep } from "node:path";

const MIME = {
  ".css": "text/css; charset=utf-8",
  ".html": "text/html; charset=utf-8",
  ".jpeg": "image/jpeg",
  ".jpg": "image/jpeg",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".map": "application/json; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".png": "image/png",
  ".svg": "image/svg+xml",
};

const root = resolve(process.env.PENPOT_MCP_PLUGIN_ROOT ?? ".");
const host = process.env.PENPOT_MCP_PLUGIN_SERVER_HOST ?? "127.0.0.1";
const port = Number(process.env.PENPOT_MCP_PLUGIN_SERVER_PORT ?? "4400");
const origin = process.env.PENPOT_MCP_PLUGIN_SERVER_ORIGIN ?? "*";

const end = (res, status) => {
  res.writeHead(status);
  res.end();
};

const server = createServer((req, res) => {
  res.setHeader("Access-Control-Allow-Origin", origin);
  res.setHeader("Access-Control-Allow-Private-Network", "true");
  res.setHeader("Vary", "Origin");

  if (req.method === "OPTIONS") {
    res.setHeader("Access-Control-Allow-Methods", "GET, HEAD, OPTIONS");
    res.setHeader("Access-Control-Allow-Headers", req.headers["access-control-request-headers"] ?? "*");
    res.setHeader("Access-Control-Max-Age", "86400");
    return end(res, 204);
  }

  if (req.method !== "GET" && req.method !== "HEAD") return end(res, 405);

  let file;
  try {
    const path = decodeURIComponent(new URL(req.url, "http://localhost").pathname);
    file = resolve(root, "." + (path === "/" ? "/index.html" : path));
  } catch {
    return end(res, 400);
  }

  if (file !== root && !file.startsWith(root + sep)) return end(res, 403);

  stat(file)
    .then((info) => {
      if (!info.isFile()) return end(res, 404);
      res.setHeader("Content-Type", MIME[extname(file)] ?? "application/octet-stream");
      res.setHeader("Content-Length", info.size);
      if (req.method === "HEAD") return end(res, 200);
      res.writeHead(200);
      createReadStream(file).pipe(res);
    })
    .catch(() => end(res, 404));
});

server.on("error", (error) => {
  console.error("Penpot MCP plugin server failed:", error.message);
  process.exit(1);
});

server.listen(port, host, () => {
  console.log("Penpot MCP plugin server listening on http://" + host + ":" + port);
});
