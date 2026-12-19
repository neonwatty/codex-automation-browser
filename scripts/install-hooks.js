import { spawnSync } from "node:child_process";
import { existsSync } from "node:fs";
const git = (...args) => spawnSync("git", args, { encoding: "utf8" });

function install() {
  if (process.env.CI || !existsSync(".git")) return;
  const path = git("config", "--get", "core.hooksPath").stdout?.trim();
  if (path === ".githooks") return;
  if (
    path ||
    ["pre-commit", "pre-push"].some((hook) => existsSync(".git/hooks/" + hook))
  ) {
    console.warn(
      "Existing Git hooks preserved. Chain .githooks/pre-commit and .githooks/pre-push manually.",
    );
    return;
  }
  if (git("config", "--local", "core.hooksPath", ".githooks").status !== 0)
    throw new Error("Could not configure Git hooks");
}
install();
