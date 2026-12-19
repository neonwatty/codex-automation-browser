import { createServer } from "node:http";
import { preview } from "./server.js";
import { sample } from "./sample.js";

const port = Number(process.env.PORT || 4318);
createServer(preview(sample)).listen(port, "127.0.0.1", () =>
  console.log("Open http://127.0.0.1:" + port),
);
