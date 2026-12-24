# Swift origin rollout

The authenticated Swift origin serves production. Retain Node for comparison and manual rollback. The [original cutover](../docs/roadmap.md#phase-0--finish-the-swift-foundation) began with Node serving traffic. The owner ended the watch early and stopped automatic rollback. The original approval does not authorize another switch.

**Stop after preflight.** Merging code does not install, restart or reroute either service. Leave production services and routing unchanged during staging. The release owner must authorize production installation, supervision, routing and the rollback window separately. The menu app and preview must stay local. Keep private settings, commands containing real identifiers, fingerprints and observations outside Git and CI.

## Original cutover preflight with Node serving

1. Record the reviewed commit, green target checks and the [Release package](README.md#standalone-authenticated-origin) checksum. Run `npm run check:mac`. Confirm cold grouping, synthetic denials, key overlap and retirement, fixture process replacement and Swift → Node → Swift recovery. Repeat [private comparisons](README.md#observing-a-real-schedule-change) with the same home, zone and labels. Investigate any stable difference. Skip cold private Node reads.
2. Inspect the loaded user jobs with `launchctl print` privately. Match the executable, arguments, identity, working directory, environment, restart policy and actual loopback listener to the expected deployment. Verify the Node entry point, reader, assets, labels and policy remain available for rollback. A running job with keep-alive does not establish recovery after logout or reboot.
3. Check the exact tunnel, single host rule, forced origin host, required Access validation, team, audience, loopback upstream and final 404. Use `cloudflared tunnel --config "$CONFIG" ingress validate` and `ingress rule` with both the intended URL and an unrelated hostname. Verify the current owner-only edge policy separately. Save the original route privately before any approved change.
4. Repeat [staging](STAGING.md) when identity, ingress or client behavior changes. Verify signed-out protection, signed-in Safari and native refresh, expiry, disconnect, outage recovery and rollback. A development build verifies only that build. Keep deferred Mac login and sustained sleep checks visible for the release decision.

## Refresh signing keys

Use the [automatic policy](README.md#automatic-verification-keys) for the managed origin. Cloudflare rotates the signing key. Swift only reads [published public certificates](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/authorization-cookie/validating-json/). No provider write permission or scheduled operator restart is needed.

1. Independently verify the team issuer, application audience, exact owner and host. Keep the policy owner-readable outside Git. Use separate application identities for staging and production.
2. Confirm a fresh start can load the complete key set before the listener binds. Exercise overlap, retirement, unknown keys, malformed data, unavailable issuer and recovery with synthetic identities. Never rotate an account key for a rehearsal.
3. Monitor the local Bonsai Access log for refresh failures and recovery. Check connectivity and issuer configuration immediately on failure. Known keys expire 24 hours after the last successful fetch began. A restart discards this in-memory grace period. Never restore retired pins or bypass authentication to recover availability.
4. Live key rotation remains unverified. After rotation, verify signed-in and denied reads. If readiness is uncertain, pause any planned switch and escalate. If protection is uncertain, keep access closed and escalate.
5. On an authentication, availability, freshness or parity regression, follow the [manual rollback procedure](OPERATIONS.md#restore-under-rollback-authorization) immediately under explicit rollback authorization. If authorization is missing, escalate before changing routing. Verify the retained Node service and saved ingress before restoration. Validate and reload only the intended connector, then confirm Node serves traffic, rejects unauthorized reads and accepts owner reads.

## Managed operation preparation

Use the [managed origin tools](OPERATIONS.md) with private inputs. Inspect the generated user job, compare both ingress files, and rehearse the health monitor and restore command on isolated fixtures. File restoration requires a separate connector reload to affect traffic. Obtain explicit approval before registering a job or testing login.

## Original Node-to-Swift switch (explicit approval required)

- **Service owner** — Recheck Node health and rollback access. Install the pinned package privately under a dedicated user job with an absolute launcher path, explicit data home, labels, zone, policy and separate fixed loopback port. Keep diagnostics off. Verify the loaded job, crash recovery and fresh data with authentication. Verify missing credentials return 403 on every resource. Resolve startup after login or obtain explicit acceptance of the limitation. Leave Node running.
- **Routing owner** — Prepare an ingress candidate differing only in upstream port. Validate both rules against the candidate and compare with the saved original. Confirm the tunnel job reads that file. With explicit go-ahead, atomically switch the file and reload only that connector. Preserve DNS, Access policy and tunnel identity.
- **Verification owner** — Immediately repeat signed-out and owner checks for `/`, `/data`, `/app.js` and `/styles.css`. Verify a fresh ordered inventory, history and both native refresh controls. Establish which origin answered. Monitor denials, availability, freshness, parity and resource use for 24 hours, including a scheduled change. Keep Node available throughout.
- **Rollback owner** — On any authentication, availability, freshness or parity regression, restore the saved ingress immediately under the rollback authorization. Validate and reload that same connector. Prove traffic reaches Node and repeat denied and authorized reads from the browser and phone. If protection is uncertain, keep access closed and escalate. Record recovery time and evidence privately. Stop before retiring Node or retrying the switch.
