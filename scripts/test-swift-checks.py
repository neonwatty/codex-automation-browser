"""Exercise the native Git hook in a disposable repository, including partial staging."""

import io
import json
import os
import runpy
import shutil
import subprocess
import sys
import tempfile
from contextlib import redirect_stderr, redirect_stdout
from pathlib import Path
from unittest import mock

ROOT = Path(__file__).resolve().parents[1]


def run(*args, failure=None):
    result = subprocess.run(args, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if failure is None and result.returncode == 0:
        return
    if failure and result.returncode != 0 and failure in result.stdout:
        return
    sys.exit(f"Unexpected result for {args}, expected {failure or 'success'}\n{result.stdout}")


def setup():
    run("git", "init", "-q")
    run("git", "config", "core.hooksPath", ".githooks")
    run("git", "-c", "user.name=Fixture", "-c", "user.email=test@example.invalid",
        "commit", "--allow-empty", "--no-gpg-sign", "-qm", "Initial fixture")
    Path("scripts").mkdir()
    Path("ios/Sources").mkdir(parents=True)
    Path("node_modules").symlink_to(ROOT / "node_modules", target_is_directory=True)
    for name in ["package.json", ".swiftlint.yml", "scripts/check-swift.py",
                 "scripts/check-syntax.py", "scripts/guard.js"]:
        shutil.copy2(ROOT / name, name)
    shutil.copytree(ROOT / ".githooks", ".githooks")
    Path(".gitignore").write_text("node_modules/\n")


def sample(body, total):
    return "func example() {\n" + "  print(1)\n" * body + "}\n" + "// filler\n" * (total - body - 2)


def check_staged(file, staged, working, failure=None):
    file.write_text(staged)
    run("git", "add", file)
    file.write_text(working)
    run("git", "hook", "run", "pre-commit", failure=failure)
    if file.read_text() != working or subprocess.check_output(
        ["git", "show", ":" + str(file)], text=True
    ) != staged:
        sys.exit("The hook changed the staged or unstaged content.")


def check_periphery():
    # A small local package stands in for the service and its dependencies.
    # The production scanner must see references from both consumers together.
    ios = Path("ios")
    for folder in ["Shared/Sources/BonsaiKit", "Shared/Tests/BonsaiKitTests", "ios/Sources",
                   "ios/Tests", "mac/Sources/Shadow", "mac/Tests/BonsaiServiceTests"]:
        Path(folder).mkdir(parents=True, exist_ok=True)
    shutil.copy2(ROOT / "Shared/Package.swift", "Shared/Package.swift")
    Path("mac/Package.swift").write_text("""// swift-tools-version: 6.0
import PackageDescription
let package = Package(name: "Fixture", platforms: [.macOS(.v14)], dependencies: [.package(path: "../Shared")],
  targets: [
    .executableTarget(name: "Shadow", dependencies: [.product(name: "BonsaiKit", package: "Shared")]),
    .testTarget(name: "BonsaiServiceTests", dependencies: ["Shadow"]),
  ])
""")
    Path("mac/Sources/Shadow/main.swift").write_text("import BonsaiKit\nprint(macValue())\n")
    Path("mac/Sources/Shadow/MacHelper.swift").write_text("func macTestOnlyValue() -> Int { 3 }\n")
    Path("mac/Tests/BonsaiServiceTests/Fixture.swift").write_text(
        "import Testing\n@testable import Shadow\n"
        "@Test func fixture() { #expect(macTestOnlyValue() == 3) }\n")
    Path("Shared/Sources/BonsaiKit/Consumer.swift").write_text(
        "public func macValue() -> Int { 1 }\npublic func phoneValue() -> Int { 2 }\n")
    (ios / "Sources/App.swift").write_text(
        "import BonsaiKit\n@main struct App { static func main() { print(phoneValue()) } }\n")
    for directory in ["UITests", "Assets.xcassets"]:
        shutil.copytree(ROOT / ios / directory, ios / directory)
    for name in ["Info.plist", "Defaults.xcconfig", "PrivacyInfo.xcprivacy", "project.yml"]:
        shutil.copy2(ROOT / ios / name, ios / name)
    (ios / "Sources/OnlyForTests.swift").write_text("func testOnlyValue() -> Int { 42 }\n")
    (ios / "Tests/ReachabilityTests.swift").write_text(
        "import Testing\n@testable import AutomationBrowser\n"
        "@Test func testFixture() { #expect(testOnlyValue() == 42) }\n"
    )
    Path("Shared/Sources/BonsaiKit/OnlyForTests.swift").write_text(
        "public func packageTestOnlyValue() -> Int { 7 }\n"
    )
    Path("Shared/Tests/BonsaiKitTests/ReachabilityTests.swift").write_text(
        "import Testing\nimport BonsaiKit\n"
        "@Test func testSharedFixture() { #expect(packageTestOnlyValue() == 7) }\n"
    )
    script = ROOT / "scripts/periphery.py"
    run(sys.executable, script, "debug")
    result = subprocess.run([sys.executable, script, "production"], text=True,
                            stdout=subprocess.PIPE, stderr=subprocess.STDOUT)
    if any(f"Unused function '{name}()'" in result.stdout for name in ["macValue", "phoneValue"]):
        sys.exit(f"Release scan lost a production consumer\n{result.stdout}")
    for name in ["testOnlyValue", "packageTestOnlyValue", "macTestOnlyValue"]:
        if result.returncode == 0 or f"Unused function '{name}()'" not in result.stdout:
            sys.exit(f"Release scan missed {name}\n{result.stdout}")


def check_diagnostics():
    test_ios = runpy.run_path(str(ROOT / "scripts/check-swift.py"))["test_ios"]
    test_ios.__globals__["create_simulator"] = lambda: "fixture-device"
    with tempfile.TemporaryDirectory() as directory:
        scratch = Path(directory)
        source = scratch / "FixtureTests.swift"
        source.write_text('func testExample() {\n  XCTAssertTrue(false, "private")\n}\n'
                          '@Test(arguments: [false]) func probe(flag: Bool) { #expect(flag) }\n')

        # The index can still contain a source removed from the working tree.
        tracked = f"{scratch / 'Removed.swift'}\0{source}\0"

        def failure(identifier, line):
            issue = {"nodeType": "Failure Message", "name": "private assertion value",
                     "sourceLocation": {"filePath": str(source), "lineNumber": line}}
            return {"nodeType": "Test Case", "result": "Failed", "nodeIdentifier": identifier,
                    "children": [{"nodeType": "Arguments", "name": "private", "children": [issue]}]}

        def exercise(status, response, cleanup_error=False):
            log = io.StringIO()
            commands = [None, subprocess.CompletedProcess([], status),
                        OSError("private") if cleanup_error else None]
            with mock.patch.object(subprocess, "run", side_effect=commands) as runner, \
                    mock.patch.object(subprocess, "check_output",
                                      side_effect=[response, tracked]) as read, \
                    redirect_stderr(log), redirect_stdout(log):
                code = 0
                try:
                    test_ios(scratch)
                except SystemExit as exc:
                    code = exc.code
            assert code == (status or int(cleanup_error))
            build = runner.call_args_list[1]
            assert build.kwargs["stdout"] == build.kwargs["stderr"] == subprocess.DEVNULL
            assert runner.call_args.args[0] == ["xcrun", "simctl", "delete", "fixture-device"]
            if status:
                (command,), options = read.call_args_list[0]
                assert options["stderr"] == subprocess.DEVNULL and options["timeout"] > 0
                bundle = build.args[0][build.args[0].index("-resultBundlePath") + 1]
                assert bundle.parent == scratch and command[command.index("--path") + 1] == bundle
            else:
                read.assert_not_called()
            assert "private" not in log.getvalue() and directory not in log.getvalue()
            return log.getvalue()

        assert exercise(0, None) == ""
        assert "Could not delete" in exercise(0, None, cleanup_error=True)
        tree = [failure("FixtureTests/testExample()", 2), failure("FixtureTests/probe(private:)", 4),
                failure("private", 999)]
        report = exercise(65, json.dumps({"testNodes": tree}))
        assert "FixtureTests.swift:2 testExample (XCTAssertTrue)" in report
        assert "FixtureTests.swift:4 probe (#expect)" in report
        assert "Unknown test" in report
        for missing in [OSError("private"), subprocess.TimeoutExpired("private", 15),
                        b"private", b'{"testNodes": []}']:
            assert "diagnostics unavailable" in exercise(70, missing, cleanup_error=True)


def main():
    check_diagnostics()
    # Hooks can export paths to the calling repository. Keep the fixture isolated.
    local_vars = subprocess.check_output(["git", "rev-parse", "--local-env-vars"], text=True)
    for name in local_vars.splitlines():
        os.environ.pop(name, None)
    with tempfile.TemporaryDirectory(prefix="bonsai-hook-") as folder:
        os.chdir(folder)
        try:
            setup()
            config = Path("ios/Signing.local.xcconfig")
            check_staged(config, "fixture\n", "unstaged\n", "private local data")
            run("git", "rm", "-fq", config)
            helper = Path("scripts/fixture.py")
            check_staged(helper, "if :\n", "pass\n", "SyntaxError")
            run("git", "rm", "-fq", helper)
            shell = Path("scripts/fixture.sh")
            check_staged(shell, "if then\n", "true\n", "Invalid shell syntax")
            run("git", "rm", "-fq", shell)
            file = Path("ios/Sources/Example.swift")
            bad = "func broken(  ){}\n"
            good = "func valid() {}\n"
            check_staged(file, sample(60, 300), bad)
            check_staged(file, sample(61, 300), good, "function_body_length")
            check_staged(file, sample(60, 301), good, "limit is 300")
            check_staged(file, bad, good, "[Spacing]")
            file.write_text("func uncalledExample() {}\n")
            run(sys.executable, "scripts/check-swift.py", failure="unused_declaration")
            run("git", "rm", "-fq", file)
            check_periphery()
        finally:
            os.chdir(ROOT)
    print("Staging, SwiftLint and Periphery test-only reference fixtures passed.")


if __name__ == "__main__":
    main()
