# SwiftUI connectivity prototype

Projects and Types are two native directories backed by the same read-only inventory. Tap through to schedules, statuses and run metadata. Pull down on a directory to fetch the latest inventory. The app keeps the inventory and OAuth access token in memory. Disconnect clears both. A public client identifier is the only OAuth value saved to preferences.

## Run in the simulator

Use Xcode with an iOS 26 or newer simulator and XcodeGen. Generate the local project inside this directory.

```sh
xcodegen generate
open AutomationBrowser.xcodeproj
```

For local testing, start `npm run live` from the repository root. In the scheme's Run arguments, add `--local`. Only a Debug build on Simulator supports that flag, which reads the Mac's loopback server on port 4319. This test does not exercise Cloudflare. Remove the argument for a remote test. Normal builds never switch to loopback after failed authentication.

## Remote proof of concept

Configure a self-hosted [Cloudflare Access application with Managed OAuth](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/managed-oauth/) and an explicit native redirect URI of `com.automationbrowser.mobile:/oauth/callback`. Keep the existing owner policy and origin assertion checks in place. The app uses dynamic client registration, authorization code with PKCE, and a resource indicator for the configured application origin. It requires an exact state and callback match. It never follows login redirects in the API client.

Create an ignored `Host.local.xcconfig` alongside `Defaults.xcconfig` with your own application and team hostnames.

```text
AUTOMATION_HOST = app.example.org
ACCESS_HOST = example.cloudflareaccess.com
```

The generated app bundle contains those hostnames. Never put credentials in the build settings. Select your signing team and a unique bundle identifier before installing on a device. This prototype requires sign-in again after an access token expires or the process exits. A production version would need a separate decision about longer-lived grants and Keychain persistence.

## Checks

```sh
xcrun swift-format lint --strict Sources/*.swift Tests/*.swift
xcodegen generate
xcodebuild test -scheme AutomationBrowser -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=latest'
```

Tests exercise callback validation, the authorization and data request sequence with synthetic responses, and grouping. Verify an actual owner sign-in and authenticated refresh separately before relying on the remote client.
