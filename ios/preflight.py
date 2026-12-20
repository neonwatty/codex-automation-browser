"""Check a local Bonsai archive. Never signs, provisions or uploads anything."""

import argparse
import json
import plistlib
import re
import subprocess
import tempfile
from pathlib import Path

IOS = Path(__file__).resolve().parent


def require(condition, message):
    if not condition:
        raise SystemExit("Bonsai preflight failed: " + message)


def plist(path):
    return plistlib.loads(path.read_bytes())


def check_options():
    options = plist(IOS / "TestFlight.plist")
    require(options.get("method") == "app-store-connect", "Unexpected distribution method")
    require(options.get("destination") == "upload", "Unexpected distribution destination")
    require(options.get("signingStyle") == "automatic", "Use automatic signing")
    require(options.get("testFlightInternalTestingOnly") is True, "Internal-only flag missing")


def check_assets(app, info):
    for key in ("CFBundleIcons", "CFBundleIcons~ipad"):
        icon = info[key]["CFBundlePrimaryIcon"]
        require(icon["CFBundleIconName"] == "AppIcon", "App icon is missing")
    assets = json.loads(subprocess.check_output(["xcrun", "assetutil", "--info", app / "Assets.car"]))
    require(any(
        item.get("Name") == "AppIcon" and item.get("Opaque")
        and item.get("PixelWidth") == item.get("PixelHeight") == 1024
        for item in assets
    ), "Missing opaque 1024px icon")
    require(any(item.get("Name") == "Bonsai" for item in assets), "Missing sign-in image")
    privacy = plist(app / "PrivacyInfo.xcprivacy")
    require(any(
        entry["NSPrivacyAccessedAPIType"] == "NSPrivacyAccessedAPICategoryUserDefaults"
        and "CA92.1" in entry["NSPrivacyAccessedAPITypeReasons"]
        for entry in privacy["NSPrivacyAccessedAPITypes"]
    ), "Missing UserDefaults reason")


def check_connection(info, fixture):
    require(info["CFBundleURLTypes"][0]["CFBundleURLSchemes"] == ["com.automationbrowser.mobile"],
            "Check the approved OAuth redirect scheme")
    if fixture:
        require(info["AutomationHost"] == "example.invalid"
                and info["AccessHost"] == "example.cloudflareaccess.com", "Unexpected fixture hosts")
        return
    for key in ("AutomationHost", "AccessHost"):
        host = info.get(key, "")
        require(re.fullmatch(r"[a-zA-Z0-9.-]+", host) and "." in host
                and not host.endswith((".invalid", ".example.org", ".localhost"))
                and host != "example.cloudflareaccess.com", "Configure " + key)


def check_archive(archive, fixture=False, signed=False):
    props = plist(archive / "Info.plist")["ApplicationProperties"]
    app = archive / "Products" / props["ApplicationPath"]
    info = plist(app / "Info.plist")
    require(info["DTPlatformName"] == "iphoneos" and "arm64" in props["Architectures"],
            "Expected an arm64 device archive")
    require(info["CFBundleDisplayName"] == "Bonsai", "Unexpected display name")
    require(info["CFBundleIdentifier"] == props["CFBundleIdentifier"], "Bundle IDs disagree")
    orientations = {"Portrait", "PortraitUpsideDown", "LandscapeLeft", "LandscapeRight"}
    require(set(info["UISupportedInterfaceOrientations~ipad"]) ==
            {"UIInterfaceOrientation" + side for side in orientations}, "Incomplete iPad orientations")
    check_assets(app, info)
    check_connection(info, fixture)
    if signed:
        require(props.get("Team") and props.get("SigningIdentity"), "Archive is unsigned")
        subprocess.run(["codesign", "--verify", "--strict", app], check=True)
    print("Checked", info["CFBundleIdentifier"], info["CFBundleShortVersionString"],
          "build", info["CFBundleVersion"], "(signed)" if signed else "(unsigned rehearsal)")


def rehearse(fixture):
    with tempfile.TemporaryDirectory(prefix="bonsai-") as scratch:
        archive = Path(scratch) / "Bonsai.xcarchive"
        subprocess.run(["xcodegen", "generate"], cwd=IOS, check=True)
        command = [
            "xcodebuild", "archive", "-quiet", "-project", "AutomationBrowser.xcodeproj",
            "-scheme", "AutomationBrowser", "-configuration", "Release",
            "-destination", "generic/platform=iOS", "-archivePath", archive,
            "-derivedDataPath", Path(scratch) / "DerivedData", "CODE_SIGNING_ALLOWED=NO",
        ]
        if fixture:
            command += ["AUTOMATION_HOST=example.invalid", "ACCESS_HOST=example.cloudflareaccess.com"]
        subprocess.run(command, cwd=IOS, check=True)
        check_archive(archive, fixture=fixture)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--fixture", action="store_true", help="Rehearse with dummy hosts in CI")
    mode.add_argument("--signed", type=Path, metavar="ARCHIVE", help="Verify an existing signed archive")
    args = parser.parse_args()
    check_options()
    if args.signed:
        check_archive(args.signed, signed=True)
    else:
        rehearse(args.fixture)


if __name__ == "__main__":
    main()
