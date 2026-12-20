import { isAbsolute } from "node:path";
import { setTimeout as pause } from "node:timers/promises";
import { compare, UnstableInput } from "./compare.js";
import { readLocal } from "../reader/local.js";

export async function observe(env, attempts, between, reference = readLocal) {
  const result = {
    matched: 0,
    discarded: 0,
    unavailable: 0,
    mismatches: 0,
    changed: false,
  };
  let previous;
  for (let sample = 0; sample < attempts; sample++) {
    if (sample) await between();
    try {
      let current;
      const { mismatches } = compare(
        env,
        (options) => {
          const value = reference(options);
          current = new Map(
            value.tasks.map((task) => [task.key, [task.nextRun, task.lastRun]]),
          );
          return value;
        },
        true,
      );
      if (mismatches) {
        result.mismatches = mismatches;
        break;
      }
      result.matched++;
      for (const [key, [next, last]] of current) {
        const prior = previous?.get(key);
        if (prior && (next !== prior[0] || last !== prior[1]))
          result.changed = true;
      }
      previous = current;
      if (result.changed && result.matched >= 3) break;
    } catch (error) {
      if (error instanceof UnstableInput) result.discarded++;
      else {
        result.unavailable++;
        break;
      }
    }
  }
  return result;
}

async function main() {
  const [flag, count, seconds, ...extra] = process.argv.slice(2);
  const attempts = Number(count);
  const interval = Number(seconds);
  const env = process.env;
  if (
    flag !== "--private" ||
    extra.length ||
    env.CI ||
    !isAbsolute(env.CODEX_HOME ?? "") ||
    !Number.isInteger(attempts) ||
    attempts < 3 ||
    attempts > 120 ||
    !Number.isInteger(interval) ||
    interval < 1 ||
    interval > 600
  ) {
    throw new Error("Invalid settings");
  }
  const result = await observe(env, attempts, () => pause(interval * 1000));
  console.log(JSON.stringify(result));
  if (
    !result.changed ||
    result.matched < 3 ||
    result.mismatches ||
    result.unavailable
  )
    process.exitCode = 1;
}
if (import.meta.main) {
  main().catch(() => {
    console.error(
      "Provide an explicit CODEX_HOME and --private <attempts> <seconds> outside CI.",
    );
    process.exitCode = 1;
  });
}
