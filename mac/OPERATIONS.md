# Managed origin tools

The tools prepare a macOS user job, check local health and restore a previously saved configuration. They never load a job, switch traffic to Swift, reload a connector or change Access. The release owner controls those actions separately. Keep Node available. See the [cutover gates](CUTOVER.md).

## Prepare offline

Use Python 3.9 or later on the deployment Mac. Build the [Release package](README.md#standalone-authenticated-origin) in its intended stable private location. Use absolute paths outside Git. Keep the package, plan and original tunnel file in directories writable only by the operator. The policy and tunnel file must be private regular files owned by that user. The tool uses the configured port solely to prepare a candidate.

Export `CODEX_HOME`, `BONSAI_ZONE`, `BONSAI_LABELS`, `BONSAI_ACCESS` and `BONSAI_PORT`. Supply the intended [automatic key policy](README.md#automatic-verification-keys). Offline pins are allowed for fixture hosts ending in `.invalid`. Choose a distinct available Swift port in 49152–65535. Set shell variables for a new private plan directory, the package directory, the existing Node port and the original tunnel configuration. Keep the resolved socket path `$PLAN/read.sock` under 104 bytes.

```sh
python3 mac/operations.py prepare "$PLAN" "$PACKAGE" "$NODE_PORT" "$CONFIG"
```

Use only a trusted package built from the reviewed revision. Preparation checks the launcher and executable signature, runs the packaged `Shadow check-origin` to validate the policy, zone and web assets without binding or contacting the issuer, checks the job with `plutil` and records hashes for the package and plan files. Keep the plan private and unchanged. Hashes detect accidental drift within this trusted directory. Rebuild a fresh plan for any revised package or changed input.

- `local.bonsai.origin.plist` describes the authenticated launcher with explicit environment, startup on load, keep-alive and a 30-second restart throttle. Inspect the settings and check for a conflicting job before any registration. The menu app stays separate.
- `node.yml` holds the original bytes. `swift.yml` substitutes the port on one literal `service: http://127.0.0.1:PORT` line. This is a narrow text substitution. Independently verify the actual host, rule order, Access settings, credentials reference, fallback 404 and the intended service on **both** files using the connector's ingress validator and rule matcher. Stop on any ambiguity.
- The plan alone provides no supervision or login persistence. Keep the login test deferred. Only after separate authorization should the operator load the reviewed job into the intended user domain and verify the loaded job and restart behavior.

## Check a running origin

```sh
python3 mac/operations.py health "$PLAN" --wait 60
python3 mac/operations.py health "$PLAN" --watch --wait 60
```

Run one probe at a time. The one-shot command checks the package hashes and execute permissions, expected executable path, single IPv4 loopback listener and direct unauthenticated denials on all four routes. When it prints that it is waiting, refresh an already authenticated client connected to this origin. No credentials go into the probe. Use fixtures or isolated staging before routing. Repeat through the actual production route immediately after an approved switch.

The command requires a successful authorized inventory read during the wait and the same listener process afterward. An authenticated GET or HEAD to `/` or `/data` can supply the signal. A timeout, failed read or listener mismatch exits nonzero. The signal proves the local read completed. Verify the displayed data and its freshness, specific client, edge protections and parity separately.

In watch mode each interval checks the listener, package and denials. Idle means no authenticated read observed. A failed read or a failed check stops the watch. Intervals are 1–300 seconds. Use Control-C to stop. Only the process ID and success bit travel over the temporary Unix datagram socket in the private plan directory. Events are best effort. There is no stored history. After a forced exit, confirm no probe is active before removing a stale socket. Monitor refresh errors separately in the [Access log](README.md#automatic-verification-keys).

## Restore under rollback authorization

Stop competing edits. Check the retained Node process and validate the saved ingress. The following command **changes the configuration file** when the original path currently holds the exact Swift candidate.

```sh
python3 mac/operations.py restore "$PLAN" "$CONFIG"
```

The tool checks the saved hashes and route pair, takes an advisory file lock and rechecks the current file before atomic replacement. An already restored file needs no rewrite. On drift or failure, inspect privately and escalate. Do not blindly overwrite concurrent changes. The tool restores the original contents with owner-only access. It cannot prove which configuration a running connector uses. Validate and reload only the intended connector under the rollback authorization, then verify Node, signed-out denial and working owner reads. Keep access closed if protection is uncertain.

## Fixture proof

`npm run check:mac` creates disposable policies, packages, jobs and routes. It runs the generated launcher and environment directly, checks real loopback reads, loss and recovery of the required database, idle monitoring, conflicting edits and exact restoration. It performs no launchd registration, login, production route change or live failover.
