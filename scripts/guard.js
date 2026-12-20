import { execFileSync } from "node:child_process";
import { existsSync, readFileSync } from "node:fs";

const git = (...args) => execFileSync("git", args, { encoding: "utf8" });
const staged = process.argv.includes("--staged");
const files = staged
  ? git("diff", "--cached", "--name-only", "--diff-filter=ACMRT", "-z")
  : git("ls-files", "--cached", "--others", "--exclude-standard", "-z");
const catalogMetadata = new Set([
  "ios/Assets.xcassets/Contents.json",
  "ios/Assets.xcassets/AppIcon.appiconset/Contents.json",
  "ios/Assets.xcassets/Bonsai.imageset/Contents.json",
]);
const personal =
  /(^|\/)(?:\.tools|\.build|DerivedData|[^/]+\.xcodeproj|private|snapshots?|\.codex|\.cloudflared|[^/]+\.xcarchive|[^/]+\.xcresult)(\/|\.|$)|(^|\/)\.env|\.(?:sqlite\d*|db)(?:-.*)?$|\.(?:toml|pem|key|jsonl?|log|p8|p12|ipa|mobileprovision|local\.xcconfig)$/i;
for (const file of files.split("\0")) {
  if (!file || file === "package-lock.json" || (!staged && !existsSync(file)))
    continue;
  if (
    personal.test(file) &&
    file !== "package.json" &&
    !catalogMetadata.has(file)
  ) {
    console.error(
      file + " may contain private local data. Keep it outside the repository.",
    );
    process.exitCode = 1;
    continue;
  }
  const source = staged ? git("show", ":" + file) : readFileSync(file, "utf8");
  if (source.includes("\0")) continue;
  const lines = source.split("\n").length - Number(source.endsWith("\n"));
  if (lines > 300) {
    console.error(file + " has " + lines + " lines. The limit is 300.");
    process.exitCode = 1;
  }
}
