import assert from "node:assert/strict";
import { execFileSync, spawn, spawnSync } from "node:child_process";
import { once } from "node:events";
import {
  chmodSync,
  existsSync,
  readFileSync,
  realpathSync,
  renameSync,
  statSync,
  writeFileSync,
} from "node:fs";
import { join } from "node:path";
import { fixture, serve, syntheticPolicy } from "./fixtures.js";

const program = "mac/operations.py";
const upstream = 43210;
const original = `ingress:
  - hostname: inventory.example.invalid
    service: http://127.0.0.1:${upstream}
  - service: http_status:404
`;

function operate(args, env, expected = 0) {
  const result = spawnSync("python3", [program, ...args], {
    env: { PATH: process.env.PATH, ...env },
    encoding: "utf8",
    timeout: 15000,
  });
  assert.doesNotMatch(
    result.stdout + result.stderr,
    /secret|example|bonsai-test-|Traceback/,
  );
  assert.equal(result.status, expected, result.stderr);
}

function routeTests(plan, config, port) {
  const candidate = readFileSync(join(plan, "swift.yml"), "utf8");
  const saved = join(plan, "node.yml");
  assert.equal(candidate, original.replace(String(upstream), String(port)));
  assert.equal(readFileSync(saved, "utf8"), original);
  assert.equal(readFileSync(config, "utf8"), original);
  const restore = ["restore", plan, config];
  operate(restore);
  writeFileSync(config, candidate + "# intervening change\n");
  operate(restore, {}, 1);
  assert.equal(
    readFileSync(config, "utf8"),
    candidate + "# intervening change\n",
  );
  writeFileSync(config, candidate);
  writeFileSync(saved, original + "# corrupted\n");
  operate(restore, {}, 1);
  assert.equal(readFileSync(config, "utf8"), candidate);
  writeFileSync(saved, original);
  operate(restore);
  assert.equal(readFileSync(config, "utf8"), original);
  assert.equal(statSync(config).mode & 0o777, 0o600);
  operate(restore);
}

function prepare(home, dir, settings, port) {
  const plan = join(home, "plan");
  const config = join(home, "tunnel.yml");
  const args = ["prepare", plan, dir, String(upstream), config];
  writeFileSync(config, original.replace(String(upstream), String(port)), {
    mode: 0o600,
  });
  operate(["prepare", plan, dir, String(port), config], settings, 1);
  assert.ok(!existsSync(plan));
  writeFileSync(config, original + original);
  operate(args, settings, 1);
  assert.ok(!existsSync(plan));
  writeFileSync(config, original);
  const bad = join(home, "incomplete");
  writeFileSync(
    bad,
    JSON.stringify({ host: "inventory.example.org", keySource: "cloudflare" }),
    { mode: 0o600 },
  );
  operate(args, { ...settings, BONSAI_ACCESS: bad }, 1);
  assert.ok(!existsSync(plan));
  operate(args, settings);
  operate(args, settings, 1);
  const plist = join(plan, "local.bonsai.origin.plist");
  const source = readFileSync(plist, "utf8");
  assert.doesNotMatch(source, /publicKeys|example|DIAGNOSTICS|secret/);
  const spec = JSON.parse(
    execFileSync("/usr/bin/plutil", ["-convert", "json", "-o", "-", plist]),
  );
  assert.deepEqual(spec.ProgramArguments, [realpathSync(join(dir, "start"))]);
  assert.equal(spec.KeepAlive, true);
  assert.equal(spec.RunAtLoad, true);
  assert.equal(spec.EnvironmentVariables.BONSAI_PORT, String(port));
  assert.equal(statSync(plan).mode & 0o777, 0o700);
  assert.equal(statSync(plist).mode & 0o777, 0o600);
  routeTests(plan, config, port);
  return { spec, plan };
}

async function probe(t, plan, trigger, expected, wait = "8") {
  const child = spawn("python3", [program, "health", plan, "--wait", wait], {
    stdio: ["ignore", "pipe", "pipe"],
  });
  t.after(() => {
    if (child.exitCode === null && !child.signalCode) child.kill();
  });
  const done = once(child, "exit");
  let output = "";
  child.stderr.on("data", (data) => {
    output += data;
  });
  child.stdout.on("data", (data) => {
    output += data;
  });
  await Promise.race([once(child.stdout, "data"), done]);
  assert.match(output, /Waiting for an authenticated inventory read/);
  await trigger();
  assert.deepEqual(await done, [expected, null], output);
  if (expected === 1) {
    assert.match(
      output,
      wait === "1" ? /before timeout/ : /Authenticated inventory read failed/,
    );
  }
  assert.ok(!existsSync(join(plan, "read.sock")));
  assert.doesNotMatch(output, /secret|example|bonsai-test-|Traceback/);
}

async function monitor(t, plan, get, policy) {
  const child = spawn("python3", [
    program,
    "health",
    plan,
    "--watch",
    "--wait",
    "1",
  ]);
  const done = once(child, "exit");
  t.after(() => {
    if (child.exitCode === null && !child.signalCode) child.kill();
  });
  async function line() {
    const result = await Promise.race([once(child.stdout, "data"), done]);
    assert.ok(Buffer.isBuffer(result[0]));
    return String(result[0]);
  }
  assert.match(await line(), /Waiting/);
  assert.match(await line(), /Idle/);
  const next = line();
  assert.equal((await get("/data", policy.identity())).status, 200);
  assert.match(await next, /Read observed/);
  child.kill();
  assert.deepEqual(await done, [143, null]);
  assert.ok(!existsSync(join(plan, "read.sock")));
}

export async function exerciseOperations(t, dir, port) {
  const { home, file, env } = fixture(t);
  const policy = syntheticPolicy(home);
  chmodSync(policy.file, 0o600);
  const settings = {
    ...env,
    BONSAI_ACCESS: policy.file,
    BONSAI_PORT: String(port),
  };
  const { spec, plan } = prepare(home, dir, settings, port);
  const args = ["health", plan, "--wait", "1"];
  operate(args, {}, 1);
  const get = await serve(
    t,
    spec.EnvironmentVariables,
    "origin",
    spec.ProgramArguments[0],
  );
  assert.equal(get.port, port);
  await probe(
    t,
    plan,
    async () => {
      assert.equal((await get("/data", { host: policy.host })).status, 403);
      assert.equal((await get("/app.js", policy.identity())).status, 200);
    },
    1,
    "1",
  );
  await probe(
    t,
    plan,
    async () => {
      assert.equal((await get("/data", { host: policy.host })).status, 403);
      assert.equal((await get("/data", policy.identity())).status, 200);
    },
    0,
  );
  const launcher = spec.ProgramArguments[0];
  chmodSync(launcher, 0o600);
  try {
    const result = spawnSync("python3", [program, ...args], {
      encoding: "utf8",
      timeout: 5000,
    });
    assert.equal(result.status, 1);
    assert.equal(result.stdout, "");
  } finally {
    chmodSync(launcher, 0o700);
  }
  await monitor(t, plan, get, policy);
  await verifyRecovery(t, file, plan, get, policy);
}

async function verifyRecovery(t, file, plan, get, policy) {
  renameSync(file, file + ".away");
  try {
    await probe(
      t,
      plan,
      async () => {
        assert.equal((await get("/data", policy.identity())).status, 503);
      },
      1,
    );
  } finally {
    renameSync(file + ".away", file);
  }
  await probe(
    t,
    plan,
    async () => {
      assert.equal((await get("/data", policy.identity())).status, 200);
    },
    0,
  );
}
