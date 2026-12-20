import { spawn } from "node:child_process";
import { generateKeyPairSync, sign, createHash } from "node:crypto";
import { once } from "node:events";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { request } from "node:http";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { DatabaseSync } from "node:sqlite";

export const binary = "mac/.build/debug/Shadow";
export function fixture(t) {
  const home = mkdtempSync(join(tmpdir(), "bonsai-test-"));
  t.after(() => rmSync(home, { recursive: true, force: true }));
  mkdirSync(join(home, "sqlite"));
  const file = join(home, "sqlite", "codex.db");
  const db = new DatabaseSync(file);
  db.exec(`
    CREATE TABLE automations(id,name,kind,status,cwds,target_thread_id,rrule,model,next_run_at,next_run_nominal_at,last_run_at,prompt);
    CREATE TABLE automation_runs(automation_id,thread_id,created_at,status,inbox_title,inbox_summary);
    INSERT INTO automations VALUES
    ('secret-a','A','cron','ACTIVE','["/secret/demo"]',NULL,'FREQ=YEARLY;COUNT=1','model',NULL,1,0,'prompt'),
    ('secret-b','CI检查 自动PR 检查SEO','heartbeat','PAUSED',NULL,'secret-chat','FREQ=HOURLY',NULL,0,0,NULL,'prompt'),
    ('secret-c','Sentry issues','cron','ACTIVE','["/secret/a","/secret/b"]',NULL,
    'RRULE:FREQ=WEEKLY;BYDAY=TU,FR;BYHOUR=7,9;BYMINUTE=5;BYSECOND=0',NULL,1710061200000,1710060600000,NULL,NULL);
    INSERT INTO automation_runs VALUES
    ('secret-a','secret-1',0,'ARCHIVED',NULL,'summary'),
    ('secret-a','secret-2',1,'PENDING_REVIEW','</script>','summary'),
    ('orphan','secret-3',2,'OTHER','orphan','summary');
  `);
  db.close();
  const labels = join(home, "labels");
  writeFileSync(
    labels,
    JSON.stringify({
      aliases: { demo: "Orchard" },
      tags: {
        [createHash("sha256").update("secret-a").digest("hex")]: ["Custom"],
      },
      icons: { Orchard: ["sprout", "acc"] },
    }),
  );
  const env = {
    CODEX_HOME: home,
    BONSAI_LABELS: labels,
    BONSAI_ZONE: "America/Los_Angeles",
  };
  return { home, file, env };
}

export async function serve(t, env, mode = "serve", launcher) {
  const child = spawn(launcher ?? binary, launcher ? [] : [mode], {
    cwd: launcher ? env.CODEX_HOME : undefined,
    env,
    stdio: ["pipe", "pipe", "ignore"],
  });
  t.after(async () => {
    if (child.exitCode == null && child.signalCode == null) {
      const done = once(child, "exit");
      const timer = setTimeout(() => child.kill("SIGKILL"), 5000);
      child.kill();
      try {
        await done;
      } finally {
        clearTimeout(timer);
      }
    }
  });
  const [line] = await Promise.race([
    once(child.stdout, "data"),
    once(child, "exit").then(() => {
      throw new Error("Server exited");
    }),
  ]);
  const port = Number(
    String(line).match(/^Listening on 127\.0\.0\.1:(\d+)/)[1],
  );
  return Object.assign(loopback(port), { child, port });
}

export function loopback(port) {
  return (path, headers = {}, method = "GET") =>
    new Promise((resolve, reject) => {
      const req = request(
        { hostname: "127.0.0.1", port, path, headers, method, agent: false },
        (res) => {
          let body = "";
          res.setEncoding("utf8");
          res.on("data", (chunk) => (body += chunk));
          res.on("end", () =>
            resolve({ body, status: res.statusCode, headers: res.headers }),
          );
        },
      );
      req.on("error", reject);
      req.setTimeout(5000, () => req.destroy(new Error("timeout")));
      req.end();
    });
}

export function syntheticPolicy(
  home,
  kid = "test",
  host = "inventory.example.invalid",
) {
  const { privateKey, publicKey } = generateKeyPairSync("rsa", {
    modulusLength: 2048,
  });
  const file = join(home, "policy");
  const issuer = "https://example.cloudflareaccess.com";
  const owner = "owner@example.invalid";
  const publicKeys = {
    [kid]: publicKey
      .export({ format: "der", type: "pkcs1" })
      .toString("base64"),
  };
  writeFileSync(
    file,
    JSON.stringify({ host, issuer, owner, audience: "app", publicKeys }),
  );
  const encode = (value) =>
    Buffer.from(JSON.stringify(value)).toString("base64url");
  function identity(changes = {}, header = {}) {
    const claims = {
      iss: issuer,
      aud: ["app"],
      email: owner,
      exp: Math.floor(Date.now() / 1000) + 120,
      ...changes,
    };
    const msg = encode({ alg: "RS256", kid, ...header }) + "." + encode(claims);
    const signature = sign("sha256", Buffer.from(msg), privateKey).toString(
      "base64url",
    );
    return { host, "Cf-Access-Jwt-Assertion": msg + "." + signature };
  }
  return { host, identity, file };
}
