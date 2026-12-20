# Bonsai internal beta

Use the existing XcodeGen scheme `AutomationBrowser`. The Home Screen name is **Bonsai**. The first TestFlight build used the name Flywheel. Keep the registered bundle ID `com.neonwatty.flywheel` and OAuth callback `com.automationbrowser.mobile:/oauth/callback` for updates. Avoid installing the older prototype on the same device because it claims the same URL scheme.

## Rehearse without an Apple account

From `ios/`, run `python3 preflight.py` on the configured Mac. It regenerates the Xcode project and checks a temporary unsigned Release archive for iPhone and iPad. It checks the icon, signing options, device platform, privacy reason, host settings, callback and supported orientations. The temporary archive is discarded. The command never provisions, signs or uploads.

For CI and fresh checkouts, use `python3 preflight.py --fixture` to override the two hosts with placeholders. A fixture archive cannot connect to the private reader.

## Prepare the account

1. Sign in to Xcode and App Store Connect. Verify active program membership, the intended team, role and outstanding agreements.
2. Use the existing iOS record **Bonsai – Agent Automations** with the SKU `flywheel-ios` and English (U.S.) as the primary language. Anyone distributing an independent fork needs their own [app record](https://developer.apple.com/help/app-store-connect/create-an-app-record/add-a-new-app/) and bundle ID.
3. Create `Signing.local.xcconfig` alongside `Defaults.xcconfig`. Enter the team ID with `DEVELOPMENT_TEAM = YOUR_TEAM_ID`. Override `FLYWHEEL_BUNDLE_ID` here only if Apple registration requires a different ID. Keep [host configuration](README.md#remote-proof-of-concept) separate. XcodeGen preserves these ignored files.
4. Check the version and build number in `project.yml` before archiving. Xcode can increment build numbers during upload. Never commit credentials, profiles, archives or real inventory.

## Sign and validate

Only after confirming the team and authorizing provisioning, run these commands from `ios/`. Use a fresh archive path for each release.

```sh
xcodegen generate
archive="$HOME/Library/Developer/Xcode/Archives/Bonsai-$(date +%Y%m%d-%H%M%S).xcarchive"
xcodebuild archive -project AutomationBrowser.xcodeproj \
  -scheme AutomationBrowser -configuration Release \
  -destination 'generic/platform=iOS' -archivePath "$archive" \
  -allowProvisioningUpdates
python3 preflight.py --signed "$archive"
```

Compare the printed bundle ID with the app record. Confirm the selected team, the two production hosts and the signing identity. Run Apple's validation in Xcode Organizer. The local checks cannot confirm Apple accepts the archive.

## Distribute privately

Before each upload, check [internal groups](https://developer.apple.com/help/app-store-connect/test-a-beta-version/add-internal-testers/) and their automatic distribution settings. Use a group containing only the owner.

The following command **uploads to Apple**. Run it only after approving the specific signed build. [TestFlight.plist](TestFlight.plist) uses automatic signing and marks the build for internal testing only. When using Organizer instead, explicitly choose **TestFlight Internal Only**. Organizer does not read this plist automatically.

```sh
xcodebuild -exportArchive -archivePath "$archive" -exportPath "$(mktemp -d)" \
  -exportOptionsPlist TestFlight.plist -allowProvisioningUpdates
```

Review export compliance in App Store Connect. This build uses Apple's HTTPS stack and CryptoKit SHA-256 for the OAuth challenge. The project leaves the [encryption declaration](https://developer.apple.com/documentation/bundleresources/information-property-list/itsappusesnonexemptencryption) for the account owner to confirm.

Use a monitored feedback address. Suggested beta description and test notes follow.

> Bonsai organizes your Mac’s Codex automations by project and workflow. Browse schedules, status and recent runs with read-only access.
>
> Sign in with the approved Google account. Compare Projects with your Mac, switch to Types and search for a workflow. Pull to refresh, then use the toolbar button. Check that Updated advances and the search stays in place. Verify access over cellular, then Disconnect.

After processing, add the build and invite only the owner's Apple account. Install through TestFlight on the phone. Keep the Mac awake, the reader running and the tunnel connected. Closing the app process clears its in-memory login.

## Icon source

The [Bonsai icon](Assets.xcassets/AppIcon.appiconset/Bonsai.png) uses the original Eclipse design (A), created with the built-in image generator. Two curved black branches divide a white circle into three shapes. The catalog contains a full square, opaque 1024-pixel sRGB icon and a [252-pixel sign-in image](Assets.xcassets/Bonsai.imageset/Bonsai.png) for an 84-point view at 3×. iOS applies the Home Screen mask.
