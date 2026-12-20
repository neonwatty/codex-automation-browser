// Isolated rehearsal only. Both origins always use a fresh synthetic home.
import { spawn } from "node:child_process";
import { createPublicKey, verify } from "node:crypto";
import { readFileSync, writeFileSync } from "node:fs";
import { createServer } from "node:http";
import { isAbsolute, join } from "node:path";
import { once } from "node:events";
import { readLocal } from "../reader/local.js";
import { preview } from "../server.js";
import { fixture } from "./fixtures.js";

function policyAt(file) {
  if (!isAbsolute(file)) throw new Error();
  const policy = JSON.parse(readFileSync(file, "utf8"));
  const { host, issuer, owner, audience, publicKeys } = policy;
  if (
    ![host, issuer, owner, audience].every(
      (x) => typeof x === "string" && x && !/\s/.test(x),
    ) ||
    !/^bonsai-staging\.[a-z0-9.-]+$/.test(host) ||
    !/^https:\/\/[a-zA-Z0-9-]+\.cloudflareaccess\.com$/.test(issuer) ||
    !publicKeys ||
    typeof publicKeys !== "object" ||
    Array.isArray(publicKeys)
  )
    throw new Error();
  const keys = new Map();
  for (const [kid, der] of Object.entries(publicKeys)) {
    if (!kid || /\s/.test(kid) || typeof der !== "string") throw new Error();
    const key = createPublicKey({
      key: Buffer.from(der, "base64"),
      format: "der",
      type: "pkcs1",
    });
    if (
      key.asymmetricKeyType !== "rsa" ||
      !(key.asymmetricKeyDetails.modulusLength >= 2048)
    )
      throw new Error();
    keys.set(kid, key);
  }
  if (!keys.size) throw new Error();
  return { host, issuer, owner, audience, keys };
}

function accepts(req, policy) {
  try {
    const token = req.headers["cf-access-jwt-assertion"];
    if (
      req.headers.host !== policy.host ||
      !token ||
      !/^[\w-]+\.[\w-]+\.[\w-]+$/.test(token)
    )
      return false;
    const [header, body, signature] = token.split(".");
    const { alg, kid } = JSON.parse(Buffer.from(header, "base64url"));
    const key = policy.keys.get(kid);
    if (
      alg !== "RS256" ||
      !key ||
      !verify(
        "sha256",
        Buffer.from(header + "." + body),
        key,
        Buffer.from(signature, "base64url"),
      )
    )
      return false;
    const { iss, email, aud, exp, nbf, iat } = JSON.parse(
      Buffer.from(body, "base64url"),
    );
    const now = Math.floor(Date.now() / 1000);
    return (
      iss === policy.issuer &&
      email === policy.owner &&
      Array.isArray(aud) &&
      aud.includes(policy.audience) &&
      Number.isSafeInteger(exp) &&
      exp > now &&
      [nbf, iat].every(
        (t) => t === undefined || (Number.isSafeInteger(t) && t <= now),
      )
    );
  } catch {
    return false;
  }
}

async function nodeOrigin(port, policy, home, zone, labels) {
  const handle = preview(() => readLocal({ home, zone, labels }));
  const server = createServer((req, res) => {
    if (!accepts(req, policy))
      return res
        .writeHead(403, { "Cache-Control": "private, no-store" })
        .end("Forbidden");
    handle(req, res);
  });
  server.listen(port, "127.0.0.1");
  await once(server, "listening");
  console.log("Listening on 127.0.0.1:" + server.address().port);
  const stop = () => server.close();
  process.once("SIGTERM", stop);
  process.once("SIGINT", stop);
  await once(server, "close");
}

async function swiftOrigin(port, file, env, dir) {
  if (!isAbsolute(dir)) throw new Error();
  const child = spawn(join(dir, "start"), [], {
    env: { ...env, BONSAI_PORT: String(port), BONSAI_ACCESS: file },
    stdio: ["ignore", "inherit", "inherit"],
  });
  const stop = () => child.kill("SIGTERM");
  process.once("SIGTERM", stop);
  process.once("SIGINT", stop);
  const [status] = await once(child, "exit");
  if (status !== 0) throw new Error();
}

async function main() {
  const [mode, ...extra] = process.argv.slice(2);
  const {
    BONSAI_STAGE_ACCESS: file,
    BONSAI_STAGE_PORT: input,
    BONSAI_STAGE_PACKAGE: dir,
  } = process.env;
  const port = Number(input ?? 0);
  if (
    !["swift", "node"].includes(mode) ||
    extra.length ||
    !Number.isInteger(port) ||
    (port !== 0 && (port < 49152 || port > 65535))
  )
    throw new Error();
  const policy = policyAt(file);
  const { home, env } = fixture({
    after: (cleanup) => process.once("exit", cleanup),
  });
  const labels = JSON.parse(readFileSync(env.BONSAI_LABELS));
  labels.aliases.demo = "Bonsai staging " + mode;
  writeFileSync(env.BONSAI_LABELS, JSON.stringify(labels));
  if (mode === "swift") await swiftOrigin(port, file, env, dir);
  else await nodeOrigin(port, policy, home, env.BONSAI_ZONE, labels);
}

main().catch(() => {
  console.error(
    "Staging failed. Check mode, staging policy, package and port.",
  );
  process.exitCode = 1;
});
