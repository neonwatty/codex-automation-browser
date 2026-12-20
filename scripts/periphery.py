"""Scan the real simulator test graph and the device Release graph independently."""

import re
import subprocess
import sys
import tempfile
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1] / ".tools/periphery/periphery"
PROJECT = "AutomationBrowser.xcodeproj"
SCHEME = "AutomationBrowser"


def scan(ios, production):
    mode = "Release" if production else "Debug"
    roots = ["Sources"] if production else ["Sources", "Tests", "UITests"]
    expected = {p.resolve() for root in roots for p in (ios / root).rglob("*.swift")}
    if not expected:
        sys.exit(f"No Swift sources for {mode}.")
    if not TOOL.is_file() or subprocess.check_output([TOOL, "version"], text=True).strip() != "3.8.0":
        sys.exit("Expected Periphery 3.8.0. Run npm run setup:periphery on macOS.")
    print(f"Periphery • {mode} • {len(expected)} Swift files", flush=True)
    with tempfile.TemporaryDirectory(prefix="bonsai-index-") as temp:
        subprocess.run([
            "xcodebuild", "build" if production else "build-for-testing", "-quiet",
            "-project", PROJECT, "-scheme", SCHEME, "-configuration", mode,
            "-destination", "generic/platform=iOS" if production else "generic/platform=iOS Simulator",
            "-derivedDataPath", temp, "COMPILER_INDEX_STORE_ENABLE=YES", "CODE_SIGNING_ALLOWED=NO",
            "AUTOMATION_HOST=example.invalid", "ACCESS_HOST=example.cloudflareaccess.com",
            "SWIFT_TREAT_WARNINGS_AS_ERRORS=YES",
        ], cwd=ios, check=True)
        command = [
            TOOL, "scan", "--project", PROJECT, "--schemes", SCHEME, "--strict",
            "--disable-update-check", "--skip-build", "--verbose",
            "--index-store-path", Path(temp) / "Index.noindex/DataStore",
        ]
        if production:
            command.append("--exclude-tests")
        result = subprocess.run(command, cwd=ios, text=True, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT)
    # A green exit alone does not prove that the expected files were indexed.
    indexed = {Path(p).resolve() for p in re.findall(
        r"^\[index:swift:phase:one\] (.+?\.swift) \(", result.stdout, re.MULTILINE)}
    if result.returncode:
        print("\n".join(line for line in result.stdout.splitlines() if not line.startswith("[")))
        sys.exit(f"Periphery {mode} failed ({result.returncode}).")
    if expected - indexed:
        sys.exit(f"Missing {mode} index coverage: {sorted(map(str, expected - indexed))}")
    if production and any(p.parent.name in ("Tests", "UITests") for p in indexed):
        sys.exit("Test sources present in Release index.")
    print(f"Periphery {mode} passed. All expected files indexed.", flush=True)


def main():
    ios = Path("ios").resolve()
    subprocess.run(["xcodegen", "generate"], cwd=ios, check=True)
    modes = {"debug": [False], "production": [True], "both": [False, True]}
    for production in modes[sys.argv[1] if len(sys.argv) > 1 else "both"]:
        scan(ios, production)


if __name__ == "__main__":
    main()
