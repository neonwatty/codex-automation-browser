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


def test_sources():
    # Only tracked test sources can supply display names. Never print result text,
    # argument labels/values, attachments, or absolute paths from the bundle.
    files = subprocess.check_output(
        ["git", "ls-files", "-z", "--", "ios/Tests", "ios/UITests"],
        stderr=subprocess.DEVNULL, timeout=5, text=True,
    )
    sources = {}
    methods = {}
    for path in map(Path, files.split("\0")):
        if not re.fullmatch(r"[A-Za-z_]\w*\.swift", path.name, re.ASCII) or path.is_symlink():
            continue
        if not path.is_file():
            continue
        try:
            lines = path.read_text().splitlines()
        except (OSError, UnicodeError):
            continue
        sources[path.name] = lines
        for line in lines:
            match = re.match(r"\s*(?:@Test\b.*?\s+func (\w+)|func (test\w+))\(", line, re.ASCII)
            if match:
                method = match[1] or match[2]
                methods[method] = path.name
    return sources, methods


def nodes(tree):
    for node in tree:
        yield node
        yield from nodes(node.get("children", []))


def failure_label(test, sources, methods):
    identifier = test.get("nodeIdentifier", "").split("(", 1)[0]
    method = identifier.rsplit("/", 1)[-1]
    file = methods.get(method)
    label = f"{file} {method}" if file else "Unknown test"
    for issue in nodes(test.get("children", [])):
        if issue.get("nodeType") != "Failure Message":
            continue
        location = issue.get("sourceLocation", {})
        name = Path(location.get("filePath", "")).name
        number = location.get("lineNumber")
        lines = sources.get(name, [])
        if type(number) is not int or not 1 <= number <= len(lines):
            continue
        assertion = re.search(
            r"(XCTAssert(?:True|False|Equal|GreaterThan|GreaterThanOrEqual|LessThanOrEqual)?"
            r"|XCTFail|#expect|#require)\s*\(", lines[number - 1],
        )
        category = f" ({assertion[1]})" if assertion else ""
        return f"{name}:{number} {method if file else 'Unknown test'}{category}"
    return label


def report_failures(bundle):
    try:
        data = subprocess.check_output([
            "xcrun", "xcresulttool", "get", "test-results", "tests",
            "--path", bundle, "--compact",
        ], stderr=subprocess.DEVNULL, timeout=15)
        sources, methods = test_sources()
        failures = [failure_label(test, sources, methods)
                    for test in nodes(json.loads(data)["testNodes"])
                    if test["nodeType"] == "Test Case" and test.get("result") == "Failed"]
        if failures:
            for label in failures[:10]:
                print(f"iOS test failed: {label}", file=sys.stderr)
            if len(failures) > 10:
                print(f"{len(failures) - 10} more failed tests.", file=sys.stderr)
            return
    except (OSError, subprocess.SubprocessError, ValueError, TypeError, KeyError,
            AttributeError, RecursionError):
        # Missing tools, incomplete bundles and schema changes must not mask xcodebuild.
        pass
    print("iOS test diagnostics unavailable.", file=sys.stderr)


def test_ios(scratch):
    subprocess.run([sys.executable, "ios/preflight.py", "--fixture"], check=True)
    bundle = scratch / "Tests.xcresult"
    device = create_simulator()
    status = None
    try:
        status = subprocess.run([
            "xcodebuild", "test", "-quiet", "-project", "AutomationBrowser.xcodeproj",
            "-scheme", "AutomationBrowser", "-parallel-testing-enabled", "NO",
            "-destination", f"platform=iOS Simulator,id={device}",
            "-derivedDataPath", scratch / "DerivedData", "-resultBundlePath", bundle,
            "AUTOMATION_HOST=example.invalid", "ACCESS_HOST=example.cloudflareaccess.com",
            "SWIFT_TREAT_WARNINGS_AS_ERRORS=YES",
        ], cwd="ios", stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode
        if status:
            print(f"xcodebuild test failed (exit {status}).", file=sys.stderr)
            report_failures(bundle)
            sys.exit(status if status > 0 else 128 - status)
    finally:
        try:
            subprocess.run(["xcrun", "simctl", "delete", device], check=True,
                           stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except (OSError, subprocess.SubprocessError):
            print("Could not delete the test simulator.", file=sys.stderr)
            if status == 0:
                sys.exit(1)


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
