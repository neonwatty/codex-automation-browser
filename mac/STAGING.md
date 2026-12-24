# Dedicated staging rehearsal

Use a separate Cloudflare Access application, hostname, tunnel, local port, audience and policy file. Leave production services and routing unchanged during staging. This is a synthetic rehearsal. Never route to a raw preview or a menu listener. Keep the local directory, keys, account values, configuration and evidence outside the checkout.

## Prepare

1. Confirm the exact proposed hostname is unused and belongs to the intended zone. Create a self-hosted Access application for the whole hostname with only the existing owner's exact email allowed through the intended identity provider. Verify the application and policy before publishing DNS. Avoid wildcard hosts and bypass rules. Follow the [Cloudflare application guide](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/self-hosted-public-app/).
2. Create an isolated tunnel and ingress rule for only that hostname, pointing to the dedicated IPv4 loopback port. Set the catch-all to HTTP 404. Validate the ingress configuration. Never override an existing DNS entry or change production ingress.
3. Build a new [Release package](README.md#standalone-authenticated-origin) and prepare its [access file](README.md#authenticated-origin-and-cutover-criteria) using the staging audience and hostname beginning with `bonsai-staging.`. Verify the audience differs from production. Use the team's [published verification keys](https://developers.cloudflare.com/cloudflare-one/access-controls/applications/http-apps/authorization-cookie/validating-json/). Refresh public pins before the run and after rotation. Never rotate an account-wide key for a rehearsal.
4. In a private shell, set `BONSAI_STAGE_PACKAGE` to the absolute directory containing the packaged launcher, `BONSAI_STAGE_ACCESS` to the absolute staging policy path and `BONSAI_STAGE_PORT` to the reserved port in 49152–65535. Run from the repository root with dependencies installed.

## Verify and restore

- Start `npm run stage -- swift`. The two modes create new temporary fixture homes and labels, ignoring the production database and label settings. Check that an unauthenticated direct request with the staging host returns 403. Check all four resources at the edge without a session before signing in. Require the Access login flow or an explicit denial.
- Sign in as the owner and verify the **Bonsai staging swift** project, directory refresh and asset loading. Check a staging-configured native build separately. Keep credentials, browser assertions and real automation names out of evidence.
- Stop the isolated connector before switching backends. Stop only the staging process and wait for the listener to exit. Run `npm run stage -- node` on the same port. This is the Node reference with a staging-only authorization check. Verify direct denial before reconnecting, then repeat edge checks and confirm **Bonsai staging node**. Repeat with Swift and confirm the original marker.
- Stop the connector first on any discrepancy or when the rehearsal ends. Stop the staging launcher next. Keep the hostname protected while DNS exists. Revoke or remove only staging resources during approved teardown. An offline tunnel cannot serve the application.

Run `npm run check:mac` to repeat the local fixture rehearsal. A successful fixture test cannot establish edge policy, a real owner session, physical-device behavior, live key rotation or production rollback. These are separate release gates.
