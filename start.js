import { createServer } from "node:http";
import { preview } from "./server.js";

const live = process.argv.includes("--live");
const port = live ? 4319 : Number(process.env.PORT || 4318);
const host = "127.0.0.1:" + port;
const source = live
  ? (await import("./reader/local.js")).readLocal
  : (await import("./sample.js")).sample;
createServer(preview(source, live ? host : undefined)).listen(
  port,
  "127.0.0.1",
  () =>
    console.log(
      (live ? "Private local view" : "Fictional demo") + " at http://" + host,
    ),
);
