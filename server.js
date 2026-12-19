import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { buildSync } from "esbuild";

const template = readFileSync(new URL("index.html", import.meta.url), "utf8");
const { outputFiles } = buildSync({
  absWorkingDir: fileURLToPath(new URL(".", import.meta.url)),
  entryPoints: { app: "client/main.js", styles: "styles.css" },
  outdir: "dist",
  bundle: true,
  write: false,
  minify: true,
  platform: "browser",
});
const assets = new Map(
  outputFiles.map((file) => [
    "/" + file.path.split(/[\\/]/).at(-1),
    [
      file.path.endsWith(".css") ? "text/css" : "text/javascript",
      file.contents,
    ],
  ]),
);

function page(source) {
  const snapshot = typeof source === "function" ? source() : source;
  return template.replace("SNAPSHOT_DATA", () =>
    JSON.stringify(snapshot).replaceAll("<", "\\u003c"),
  );
}

export function preview(source, allowedHost) {
  return function handler(req, res) {
    res.setHeader("Cache-Control", "private, no-store");
    res.setHeader("X-Content-Type-Options", "nosniff");
    res.setHeader("Referrer-Policy", "no-referrer");
    res.setHeader("Cross-Origin-Resource-Policy", "same-origin");
    res.setHeader(
      "Content-Security-Policy",
      "default-src 'none'; base-uri 'none'; object-src 'none'; frame-ancestors 'none'; script-src 'self'; connect-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; form-action 'self'",
    );
    if (
      allowedHost &&
      (req.headers.host !== allowedHost ||
        req.headers["sec-fetch-site"] === "cross-site")
    ) {
      return res.writeHead(403).end("Local access only");
    }
    const path = req.url.split("?")[0];
    const refresh = path === "/data" && typeof source === "function";
    if (
      !["GET", "HEAD"].includes(req.method) ||
      (path !== "/" && !assets.has(path) && !refresh)
    ) {
      return res.writeHead(404).end("Not found");
    }
    try {
      const [type, body] = refresh
        ? ["application/json", JSON.stringify(source())]
        : path === "/"
          ? ["text/html", page(source)]
          : assets.get(path);
      res
        .writeHead(200, { "Content-Type": type + "; charset=utf-8" })
        .end(body);
    } catch {
      res
        .writeHead(503, { "Content-Type": "text/plain; charset=utf-8" })
        .end(
          "Cannot read local Codex data. Check CODEX_HOME, database access and schema, then reload.",
        );
    }
  };
}
