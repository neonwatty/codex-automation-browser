import { spawnSync } from "node:child_process";
import {
  closeSync,
  existsSync,
  openSync,
  readFileSync,
  readSync,
} from "node:fs";
import { homedir } from "node:os";
import { isAbsolute, join } from "node:path";
import { isDeepStrictEqual } from "node:util";
import { readLocal } from "../reader/local.js";

function differences(left, right) {
  if (isDeepStrictEqual(left, right)) return 0;
  if (!left || !right || typeof left !== "object" || typeof right !== "object")
    return 1;
  if (Array.isArray(left) !== Array.isArray(right)) return 1;
  const keys = new Set([...Object.keys(left), ...Object.keys(right)]);
  let count = 0;
  for (const key of keys)
    count +=
      Object.hasOwn(left, key) && Object.hasOwn(right, key)
        ? differences(left[key], right[key])
        : 1;
  return count;
}

// SQLite's read-only Node connection may initialize missing WAL sidecars.
// Check before each reference read so the comparator cannot mask a cold start.
function requireReadyWAL(file) {
  if (!existsSync(file)) return;
  const fd = openSync(file, "r");
  try {
    const header = Buffer.alloc(20);
    // SQLite header bytes 18 and 19 are the write and read format versions.
    if (
      readSync(fd, header, 0, 20, 0) === 20 &&
      (header[18] === 2 || header[19] === 2) &&
      (!existsSync(file + "-wal") || !existsSync(file + "-shm"))
    )
      throw new Error("WAL files unavailable");
  } finally {
    closeSync(fd);
  }
}

export class UnstableInput extends Error {}

export function compare(env, readNode = readLocal, release = false) {
  const now = Date.now();
  const zone =
    env.BONSAI_ZONE ?? Intl.DateTimeFormat().resolvedOptions().timeZone;
  const home = env.CODEX_HOME || join(homedir(), ".codex");
  if (env.BONSAI_LABELS !== undefined && !isAbsolute(env.BONSAI_LABELS))
    throw new Error("Invalid labels path");
  const labelsText = () =>
    env.BONSAI_LABELS ? readFileSync(env.BONSAI_LABELS, "utf8") : "{}";
  const original = labelsText();
  function reference() {
    requireReadyWAL(join(home, "sqlite", "codex.db"));
    requireReadyWAL(join(home, "state_5.sqlite"));
    return readNode({ home, zone, now, labels: JSON.parse(original) });
  }
  const expected = reference();
  const binary = release
    ? "mac/.build/release-check/release/Shadow"
    : "mac/.build/debug/Shadow";
  const swift = spawnSync(binary, ["compare"], {
    env: {
      ...(env.BONSAI_LABELS && { BONSAI_LABELS: env.BONSAI_LABELS }),
      CODEX_HOME: home,
      BONSAI_ZONE: zone,
      BONSAI_NOW: String(now),
    },
    stdio: ["ignore", "ignore", "ignore", "pipe"],
    maxBuffer: 128 * 1024 * 1024,
    timeout: 30000,
  });
  if (swift.status !== 0) throw new Error("Swift read failed");
  const actual = JSON.parse(swift.output[3]);
  if (!isDeepStrictEqual(expected, reference()) || original !== labelsText())
    throw new UnstableInput("Source changed during comparison");
  return {
    tasks: expected.tasks.length,
    runs: expected.tasks.reduce((n, task) => n + task.runs.length, 0),
    mismatches: differences(expected, actual),
  };
}

if (import.meta.main && process.argv.includes("--private")) {
  try {
    const result = compare(process.env);
    console.log(result);
    if (result.mismatches) process.exitCode = 1;
  } catch {
    console.error(
      "Comparison unavailable. Check build, input files or concurrent changes.",
    );
    process.exitCode = 1;
  }
}
