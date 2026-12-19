import { readFileSync } from "node:fs";
const read = (path) => readFileSync(new URL(path, import.meta.url));
export function preview(snapshot) {
  const html = read("index.html")
    .toString()
    .replace("SNAPSHOT_DATA", () =>
      JSON.stringify(snapshot).replaceAll("<", "\\u003c"),
    );
  const files = new Map([
    ["/", ["text/html", html]],
    ["/app.js", ["text/javascript", read("app.js")]],
    ["/styles.css", ["text/css", read("styles.css")]],
    [
      "/icons.js",
      ["text/javascript", read("node_modules/lucide/dist/umd/lucide.min.js")],
    ],
  ]);
  return function handler(req, res) {
    res.setHeader("Cache-Control", "private, no-store");
    res.setHeader("X-Content-Type-Options", "nosniff");
    res.setHeader("Referrer-Policy", "no-referrer");
    res.setHeader(
      "Content-Security-Policy",
      "default-src 'none'; base-uri 'none'; object-src 'none'; frame-ancestors 'none'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data:; form-action 'self'",
    );
    const route = files.get(req.url.split("?")[0]);
    if (!route || !["GET", "HEAD"].includes(req.method)) {
      res.writeHead(404).end("Not found");
      return;
    }
    res
      .writeHead(200, { "Content-Type": route[0] + "; charset=utf-8" })
      .end(route[1]);
  };
}
