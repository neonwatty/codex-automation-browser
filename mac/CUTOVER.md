# Swift origin rollout

**Stop after preflight.** Merging code leaves Node serving traffic. The release owner must authorize production installation, supervision, routing and the rollback window separately. The menu app and preview must stay local. Keep private settings, commands containing real identifiers, fingerprints and observations outside Git and CI.

## Preflight with Node serving

1. Record the reviewed commit, green target checks and the [Release package](README.md#standalone-authenticated-origin) checksum. Run `npm run check:mac`. Confirm cold grouping, synthetic denials, key overlap and retirement, fixture process replacement and Swift → Node → Swift recovery. Repeat [private comparisons](README.md#observing-a-real-schedule-change) with the same home, zone and labels. Investigate any stable difference. Skip cold private Node reads.
2. Inspect the loaded user jobs with `launchctl print` privately. Match the executable, arguments, identity, working directory, environment, restart policy and actual loopback listener to the expected deployment. Verify the Node entry point, reader, assets, labels and policy remain available for rollback. A running job with keep-alive does not establish recovery after logout or reboot.
3. Check the exact tunnel, single host rule, forced origin host, required Access validation, team, audience, loopback upstream and final 404. Use `cloudflared tunnel --config "$CONFIG" ingress validate` and `ingress rule` with both the intended URL and an unrelated hostname. Verify the current owner-only edge policy separately. Save the original route privately before any approved change.
4. Repeat [staging](STAGING.md) when identity, ingress or client behavior changes. Verify signed-out protection, signed-in Safari and native refresh, expiry, disconnect, outage recovery and rollback. A development build verifies only that build. Keep deferred Mac login and sustained sleep checks visible for the release decision.

## Refresh signing keys

Swift loads local public pins at startup. Assign an operator to check the issuer before rollout, regularly during service and whenever the provider rotates keys or an unexpected denial occurs. Without a staffed refresh plan keep Node primary.

1. Independently confirm the configured issuer and fetch its [verification keys](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/authorization-cookie/validating-json/) over HTTPS at `/cdn-cgi/access/certs`. Never take a key location from a request. Reject redirects, malformed responses, ambiguous IDs and unexpected algorithms.
2. Derive the base64 DER PKCS#1 RSA public keys by key ID. Compare the whole set, including any overlapping valid signing keys. Prepare a separate owner-readable policy with unchanged host, issuer, exact owner email and application audience. Keep staging and production identities separate. Invalid or unconfirmed material must leave the running configuration intact.
3. Rehearse on an isolated authenticated origin with synthetic data. Confirm the previous and new valid keys during overlap and deny retired and unknown keys after removal. Test startup failure with malformed keys. Never rotate an account key to test recovery.
4. Only during an authorized rollout or maintenance window, atomically replace the validated policy and restart the affected authenticated origin. Verify signed-in and denied reads. Fall back to Node on failure. Never restore revoked trust to recover availability.

## Approved operation only

- **Service owner** — Recheck Node health and rollback access. Install the pinned package privately under a dedicated user job with an absolute launcher path, explicit data home, labels, zone, policy and separate fixed loopback port. Keep diagnostics off. Verify the loaded job, crash recovery and fresh data with authentication. Verify missing credentials return 403 on every resource. Resolve startup after login or obtain explicit acceptance of the limitation. Leave Node running.
- **Routing owner** — Prepare an ingress candidate differing only in upstream port. Validate both rules against the candidate and compare with the saved original. Confirm the tunnel job reads that file. With explicit go-ahead, atomically switch the file and reload only that connector. Preserve DNS, Access policy and tunnel identity.
- **Verification owner** — Immediately repeat signed-out and owner checks for `/`, `/data`, `/app.js` and `/styles.css`. Verify a fresh ordered inventory, history and both native refresh controls. Establish which origin answered. Monitor denials, availability, freshness, parity and resource use for 24 hours, including a scheduled change. Keep Node available throughout.
- **Rollback owner** — On any authentication, availability, freshness or parity regression, restore the saved ingress immediately under the rollback authorization. Validate and reload that same connector. Prove traffic reaches Node and repeat denied and authorized reads from the browser and phone. If protection is uncertain, keep access closed and escalate. Record recovery time and evidence privately. Stop before retiring Node or retrying the switch.
