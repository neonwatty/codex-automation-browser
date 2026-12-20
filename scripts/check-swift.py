"""Run the same native checks locally and on a macOS CI runner."""

import json
import platform
import re
import subprocess
import sys
import tempfile
from pathlib import Path


def output(*args):
    return subprocess.check_output(args, text=True).strip()


def sources():
    listing = output("git", "ls-files", "-co", "--exclude-standard", "-z", "--", "*.swift")
    files = sorted({Path(name) for name in listing.split("\0") if name and Path(name).is_file()})
    if not files:
        sys.exit("No Swift sources found. Run from the repository root.")
    return files


def lint(files):
    subprocess.run(["xcrun", "swift-format", "lint", "--strict", *files], check=True)
    subprocess.run(["swiftlint", "lint", "--strict", "--quiet", *files], check=True)


def analyze(files, scratch):
    # SourceKit needs driver arguments, not Xcode's embedded Swift frontend log.
    # Compile the shared module first so SourceKit can resolve imports in the app.
    app = [str(p.resolve()) for p in files if Path("ios/Sources") in p.parents]
    if not app:
        sys.exit("Cannot check unused declarations without iOS application sources.")
    sdk = output("xcrun", "--sdk", "iphonesimulator", "--show-sdk-path")
    common = [
        "-sdk", sdk,
        "-target", platform.machine() + "-apple-ios26.0-simulator",
        "-swift-version", "6", "-DDEBUG", "-parse-as-library",
    ]
    shared = [str(p.resolve()) for p in files if Path("Shared/Sources") in p.parents]
    if shared:
        subprocess.run([
            "xcrun", "swiftc", "-module-name", "BonsaiKit", *common, "-warnings-as-errors",
            "-emit-module", "-emit-module-path", scratch / "BonsaiKit.swiftmodule", *shared,
        ], check=True)
    args = ["-module-name", "AutomationBrowser", *common, "-I", str(scratch), *app]
    subprocess.run(["xcrun", "swiftc", "-typecheck", "-warnings-as-errors", *args], check=True)
    commands = scratch / "compile_commands.json"
    commands.write_text(json.dumps([
        dict(file=path, directory=str(Path.cwd()), arguments=args) for path in app
    ]))
    result = subprocess.run(
        ["swiftlint", "analyze", "--strict", "--compile-commands", commands, *app],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
    )
    print(result.stdout, flush=True)
    if result.returncode or re.search(r"warning:|error:|sourcekit:", result.stdout):
        sys.exit("SwiftLint analysis failed.")
    if not re.search(rf"Done analyzing! .* in {len(app)} files?\.", result.stdout):
        sys.exit(f"Expected analysis of all {len(app)} app sources. Check SwiftLint and Xcode.")


def create_simulator():
    devices = json.loads(output("xcrun", "simctl", "list", "devices", "available", "-j"))
    for runtime, models in sorted(devices["devices"].items(), reverse=True):
        if ".iOS-" not in runtime or int(runtime.split(".iOS-")[1].split("-")[0]) < 26:
            continue
        for model in models:
            kind = model.get("deviceTypeIdentifier", "")
            if ".iPhone-" in kind:
                return output("xcrun", "simctl", "create", "Bonsai checks", kind, runtime)
    sys.exit("Install an iOS 26+ runtime with an iPhone simulator in Xcode.")


def test_ios(scratch):
    subprocess.run([sys.executable, "ios/preflight.py", "--fixture"], check=True)
    device = create_simulator()
    try:
        subprocess.run([
            "xcodebuild", "test", "-quiet", "-project", "AutomationBrowser.xcodeproj",
            "-scheme", "AutomationBrowser", "-parallel-testing-enabled", "NO",
            "-destination", f"platform=iOS Simulator,id={device}",
            "-derivedDataPath", scratch / "DerivedData",
            "AUTOMATION_HOST=example.invalid", "ACCESS_HOST=example.cloudflareaccess.com",
            "SWIFT_TREAT_WARNINGS_AS_ERRORS=YES",
        ], cwd="ios", check=True)
    finally:
        subprocess.run(["xcrun", "simctl", "delete", device], check=True)


def main():
    if sys.argv[1:2] == ["--lint"] and len(sys.argv) > 2:
        return lint(sys.argv[2:])
    files = sources()
    lint(files)
    with tempfile.TemporaryDirectory(prefix="bonsai-checks-") as directory:
        scratch = Path(directory)
        analyze(files, scratch)
        test_ios(scratch)
    print("Swift checks passed.")


if __name__ == "__main__":
    main()
