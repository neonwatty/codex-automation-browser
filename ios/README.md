# Bonsai for iOS

Projects and Types use the same read-only [BonsaiKit](../Shared) inventory. The generated app links the local package directly. Search by group or automation and use Filter to show scheduled, paused or missing-next-run items. Apply updates the current tab and Cancel discards the draft. Tap through to schedules, statuses and run metadata. The app keeps the inventory and OAuth access token in memory. Disconnect clears both. A public client identifier is the only OAuth value saved to preferences.

## Refresh the inventory

Pull down from the top of Projects or Types until the spinner appears, then release. You can also tap Refresh beside the title at the top of either directory. Both controls request the same inventory and preserve your tab and search. Only one request runs at a time.

The **Updated** time shows when the device last received and decoded a response. The **Read** time at the bottom comes from the Mac and has minute precision in the displayed time zone. Two successful refreshes in the same minute can have identical footers. A temporary failure keeps the last inventory and shows an error above the list. Retry with either control. If Access rejects the session, the app clears the inventory and asks you to sign in again.

## Audit runs and review coverage

Runs groups records by the Mac’s calendar day. Pull to refresh. For the most recent 80 records, the authenticated companion can supply a verified original report or an unverified inbox summary. Older entries use inventory metadata. Only structured original outcomes can enter Needs attention or the daily digest. A missing audit endpoint leaves run titles visible. A rejected session clears the inventory, reports, flags and scope choices. These choices last for the current session only.

Open Coverage from a project or Types. It compares Issue Triage, Code Health, Dependabot and Growth & Analytics, with Production Health in the list. It recognizes standardized schedule names alongside browsing tags. Paused or unscheduled matches remain visible. Open an Unknown workflow to mark it needed or exclude it. Reset scope to undo. A suggestion shows the source run’s workflow, time and evidence, with links to potentially overlapping schedules. Matching cannot establish that two schedules do equivalent work.

Open Review prompt to request the current instructions for one schedule. Authority stays unknown without verified declarations. Reference drafts use the selected schedule’s timing and a report-only workflow template. Review the reference prompt before previewing, or start from scratch. No changes or requests go to Codex.

## Run in the simulator

Use Xcode with an iOS 26 or newer simulator and XcodeGen. Generate the local project inside this directory.

```sh
xcodegen generate
open AutomationBrowser.xcodeproj
```

For a synthetic sample, launch the Debug simulator with `--browse-fixture`. For local testing, start `npm run live` from the repository root. In the scheme's Run arguments, add `--local`. Only a Debug build on Simulator supports that flag, which reads the Mac's loopback server on port 4319. This test does not exercise Cloudflare. Remove the argument for a remote test. Normal builds never switch to loopback after failed authentication.

### Preview the Runs inbox

Launch a Debug simulator with `--runs-fixture` and tap Runs. The sample day is December 22, 2026 in Phoenix. Projects, Types and Runs share the same fictional schedules. The sample assigns each run to a section in advance. No classifier or network connection is involved. Only the synthetic data is simulator-specific. Use `--owner-fixture` to exercise the live projection with synthetic owner data and no network requests.

Try filtering by project, workflow and date. Needs attention reflects the current filters. The tab badge counts all unarchived runs needing attention. Expand a daily digest to see individual routine runs. Open Yesterday to see how a missing summary stays visible.

Tap a report to mark it read and expand its evidence, actions and any next step. View schedule opens the matching sample schedule. Swipe right to flag or unflag and left to archive or restore. The expanded buttons and the context menu offer the same actions. Archiving keeps a run’s flag. Undo reverses the latest flag or archive change. These interactions stay in memory and reset on relaunch. They never update Codex.

### Rehearse recovery and expiry

Launch with `--owner-recovery-fixture` and open Runs. Refresh from Projects and return to Runs after each refresh. The first refresh shows titles only. The second keeps the last inventory and shows a connection error. The third restores the original report. Open its suggestion and preview the report-only request. Switch to Projects and refresh once more. The app should return to sign-in and hide the private tabs.

Relaunch to reset the sequence. This Debug simulator fixture supplies synthetic responses to the access client. The [UI test](UITests/CoverageTests.swift) exercises decoding and session handling without contacting the Mac or testing real OAuth.

### Preview Coverage and individual requests

With `--runs-fixture`, open Orchard in Projects and choose Coverage, or open Coverage in Types to compare all four sample projects. Toggle between matrix and list. VoiceOver and larger text use the list automatically. Scheduled cells open the existing automation. Unknown and excluded workflows stay out of the gap count.

Try Orchard’s Dependabot gap. Adapt Juniper or River, or start from scratch. Review the timing, source, proposed prompt and report-only authority. A reference with unavailable instructions cannot be adapted. To compare a suggestion with an existing schedule, open Meadow’s Growth & Analytics report in Runs and choose Review suggestion. The same weekly first-export suggestion appears in Coverage with the source run and a possible overlap warning.

These simulator fixtures use fictional scope, instructions and suggestions. Drafts are temporary and cannot be submitted.

## Remote proof of concept

Configure a self-hosted [Cloudflare Access application with Managed OAuth](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/managed-oauth/) and an explicit native redirect URI of `com.automationbrowser.mobile:/oauth/callback`. Keep the existing owner policy and origin assertion checks in place. The app uses dynamic client registration, authorization code with PKCE, and a resource indicator for the configured application origin. It requires an exact state and callback match. It never follows login redirects in the API client.

Create an ignored `Host.local.xcconfig` alongside `Defaults.xcconfig` with your own application and team hostnames.

```text
AUTOMATION_HOST = app.example.org
ACCESS_HOST = example.cloudflareaccess.com
```

The generated app bundle contains those hostnames. Never put credentials in the build settings. Select your signing team and a unique bundle identifier before installing on a device. This prototype requires sign-in again after an access token expires or the process exits. A production version would need a separate decision about longer-lived grants and Keychain persistence.

## Internal TestFlight

Follow the [distribution checklist](TESTFLIGHT.md) for the unsigned release check, signing and the owner-only beta. The public checkout uses placeholder hosts.

## Checks

```sh
xcrun swift-format lint --strict Sources/*.swift Tests/*.swift UITests/*.swift
xcodegen generate
xcodebuild test -scheme AutomationBrowser -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=latest'
```

Unit tests cover callback validation, repeated authenticated reads, overlapping refreshes, retry, access expiry and time zones. The Debug simulator UI tests use in-memory samples to check both refresh controls on both tabs, search, filters, navigation, missing next runs and history. They need no local server, credentials or private data.

Run the suite on a small iPhone simulator in light and dark appearances, including a pass with Reduce Motion enabled. The suite exercises search and detail navigation at an accessibility text size. It audits element descriptions, traits, hit regions and clipped text on Projects and an automation with no next run. These checks leave VoiceOver reading order and physical reachability for device testing.

For an approved device check, launch without simulator arguments and sign in over cellular. Use VoiceOver to follow Projects and Types into a schedule and back. Verify focus, status announcements and one-handed access with larger text and Reduce Motion. Confirm More offers Disconnect. Pull and then tap Refresh on each tab. Check that Updated advances after each response and that Read advances across a minute boundary. Compare the inventory count with the Mac reader. Keep live test results and screenshots out of source control.
