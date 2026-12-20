"""Analyze iOS, macOS and their common package together, with and without tests."""

import json
import re
import subprocess
import sys
import tempfile
from pathlib import Path

TOOL = Path(__file__).resolve().parents[1] / ".tools/periphery/periphery"
PROJECT = "AutomationBrowser.xcodeproj"
SCHEME = "AutomationBrowser"


def mac_index(mac, production):
    args = ["--package-path", mac, "--disable-automatic-resolution", "--enable-index-store", "-j", "6"]
    scratch = mac / ".build"
    if production:
        # Swift Build on Xcode 27 omits the Release index even with --enable-index-store.
        # SwiftPM's native engine still emits it. Keep its outputs separate.
        scratch /= "release-check"
        subprocess.run(["swift", "build", *args, "--build-system", "native", "-c", "release",
                        "--scratch-path", scratch], check=True)
    else:
        subprocess.run(["swift", "test", *args], check=True)
    store = scratch / ("release" if production else "debug") / "index/store"
    if not store.is_dir():
        sys.exit("SwiftPM did not emit a Mac index store.")
    return store.resolve()


def consumer_index(store, destination, shared):
    # Xcode already indexes BonsaiKit. Present the SwiftPM consumer units without
    # duplicate declarations, leaving SwiftPM's incremental build cache intact.
    # Swift Build names units File.o-HASH and native SwiftPM uses File.swift.o-HASH.
    omit = {name for source in (shared / "Sources").rglob("*.swift")
            for name in [source.stem, source.name]}
    for units in store.glob("v*/units"):
        output = destination / units.parent.name
        (output / "units").mkdir(parents=True)
        (output / "records").symlink_to(units.parent / "records", target_is_directory=True)
        for unit in units.iterdir():
            if unit.name.partition(".o-")[0] not in omit:
                (output / "units" / unit.name).symlink_to(unit)
    return str(destination)


def scan(ios, production):
    mode = "Release" if production else "Debug"
    roots = ["Sources"] if production else ["Sources", "Tests", "UITests"]
    expected = {p.resolve() for root in roots for p in (ios / root).rglob("*.swift")}
    shared = ios.parent / "Shared"
    mac = ios.parent / "mac"
    for package in [shared, mac]:
        expected.update(p.resolve() for root in roots if root != "UITests"
                        for p in (package / root).rglob("*.swift"))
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
        stores = [str(Path(temp) / "Index.noindex/DataStore"),
                  consumer_index(mac_index(mac, production), Path(temp) / "mac-index", shared)]
        if not production:
            scratch = Path(temp) / "swiftpm"
            subprocess.run(["swift", "test", "--package-path", shared, "--scratch-path", scratch,
                            "--enable-index-store", "-Xswiftc", "-warnings-as-errors"], check=True)
            stores.append(consumer_index((scratch / "debug/index/store").resolve(),
                                         Path(temp) / "test-index", shared))
        config = Path(temp) / "index.json"
        config.write_text(json.dumps(dict(indexstores=stores, plists=[str(ios / "Info.plist")],
                                          xibs=[], xcdatamodels=[], xcmappingmodels=[],
                                          test_targets=["BrowserTests", "DirectoryTests", "BonsaiKitTests",
                                                        "BonsaiServiceTests"])))
        command = [
            TOOL, "scan", "--generic-project-config", config, "--strict",
            "--disable-update-check", "--skip-build", "--verbose",
        ]
        if production:
            command.append("--exclude-tests")
        result = subprocess.run(command, cwd=ios.parent, text=True, stdout=subprocess.PIPE,
                                stderr=subprocess.STDOUT)
    # A green exit alone does not prove that the expected files were indexed.
    indexed = {Path(p).resolve() for p in re.findall(
        r"^\[index:swift:phase:one\] (.+?\.swift) \(", result.stdout, re.MULTILINE)}
    if "Declaration conflict detected" in result.stdout:
        sys.exit(f"Conflicting declarations in the {mode} index.")
    if result.returncode:
        print("\n".join(line for line in result.stdout.splitlines() if not line.startswith("[")))
        sys.exit(f"Periphery {mode} failed ({result.returncode}).")
    if expected - indexed:
        sys.exit(f"Missing {mode} index coverage: {sorted(map(str, expected - indexed))}")
    test_roots = [ios / "Tests", ios / "UITests", shared / "Tests", mac / "Tests"]
    if production and any(root in p.parents for p in indexed for root in test_roots):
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
