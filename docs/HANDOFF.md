# Handoff — expo-pinned-https

Start here when resuming work in a new Claude Code session opened in this folder.
Last updated: 2026-12-03.

## TL;DR

- Branch `feat/initial-implementation` (pushed, in sync with `origin`). `main` holds only the GitHub initial commit.
- Plan: [docs/plan/](plan/) — `00-overview.md` is the source of truth for API, trust rules, error codes, non-goals.
- Done: 01–06. Native builds pass on iOS and Android; e2e 17/17 on both (docs/e2e-results.md). README, CHANGELOG,
  `.github/workflows/ci.yml` and `publish.yml` written.
- **Not done: publishing.** The maintainer asked not to publish yet. `publish.yml` runs only on a pushed `v*` tag:
  do not push one. Before the first publish: check the `expo-pinned-https` name is free on npm, add the
  `NPM_TOKEN` secret, `npm pack --dry-run`.
- Next: open the PR `feat/initial-implementation` → `main` when the maintainer asks; the maintainer merges.

## Rules for this repo

- Git identity is repo-local: `VoidElle <lucadelc@gmail.com>` (already set in `.git/config`). Never commit with
  another identity; check `git config user.email` before the first commit.
- Work on `feat/initial-implementation`; do not push to `main`. The maintainer merges via PR.
- This library generalises code written for a private project (an IoT device's local REST API). **No vendor names,
  device IPs, certificates or pins from that project** may appear here, including this file. Before committing, grep
  the tree (excluding `node_modules`) for the vendor and device terms; ask the maintainer for them if unsure.
- Generated test certificates/keys (`test-server/certs/`) and `example/fixtures.ts` are gitignored. Keep it so.
- Root checks must stay green: `npm run build`, `npm run lint`, `npm test`.

## Commits so far

| SHA | Content |
|-----|---------|
| `107fcc1` | Plan (`docs/plan/00`–`06`) |
| `946d1ed` | Scaffold from `create-expo-module` (SDK 58). Its `prepare` failed: no `tsconfig.json` was generated, so one was added by hand and the example app was not generated |
| `aadeccd` | JS: `createPinnedClient`, config validation, axios adapter, Jest tests (2 suites, 17 tests) |
| `2c818d1` | Android client |
| `e00fc5c` | iOS client; Android host match made case-insensitive like iOS |
| `42a0dc4` | `example/` app, `scripts/make-test-certs.sh`, `scripts/make-fixtures.mjs`, `test-server/`, `docs/e2e-results.md` (all rows "not run") |

## Layout

```
src/index.ts                 createPinnedClient + validation (TypeError) + request defaults
src/axios.ts                 pinnedHttpsAdapter (subpath export "expo-pinned-https/axios", axios optional peer)
src/ExpoPinnedHttpsModule.ts requireNativeModule('ExpoPinnedHttps'); native SharedObject class PinnedClient
                             (TS name NativePinnedClient to avoid clashing with the public PinnedClient type)
src/__tests__/               jest-expo, native module mocked
ios/ExpoPinnedHttpsModule.swift  Module + Records (PinnedHostConfig, PinnedClientConfig, PinnedRequest, PinnedResponse)
ios/PinnedClient.swift       SharedObject: ephemeral URLSession, per-request PinnedTaskDelegate, error mapping, os.Logger
ios/PinnedTrust.swift        pure helpers (no ExpoModulesCore): PEM parse, SPKI header table, SPKI sha256, trust check
ios/ExpoPinnedHttps.podspec  iOS 16.4 minimum (template value), source tag v#{version}
android/.../ExpoPinnedHttpsModule.kt  Module + Records, AsyncFunction("request") Coroutine
android/.../PinnedClient.kt  SharedObject: HttpsURLConnection, per-host SSLContext, Tls12SocketFactory, pin check
android/.../PinningUtils.kt  pure JVM helpers: error codes, PEM parse, anchor-only TrustManager, SPKI sha256,
                             validatedChain, classifyError
example/                     Expo SDK 58 app, "expo-pinned-https": "file:..", autolinking nativeModulesDir ".."
scripts/make-test-certs.sh   openssl test certs → test-server/certs/, prints pins
scripts/make-fixtures.mjs    → example/fixtures.ts (PEM, pin, port per cert)
test-server/server.mjs       Node https, no deps; no args = every cert on its own port 8443–8449 (8448 unused)
```

## JS ⇄ native contract (do not change without changing all three layers)

- Native module `ExpoPinnedHttps`, SharedObject class `PinnedClient`.
- Constructor: `{ hosts: { host: string; certificates: string[] /* one PEM each */; pins: string[] }[]; debug: boolean }`.
  Invalid PEM ⇒ throws `ERR_PINNED_HTTPS_BAD_CONFIG`.
- `request({ url, method, headers, body: string | null, timeoutMs })` ⇒ `{ status, headers /* lowercased */, body }`,
  resolves for every HTTP status.
- Reject codes: `ERR_PINNED_HTTPS_BAD_URL`, `ERR_PINNED_HTTPS_UNTRUSTED`, `ERR_PINNED_HTTPS_TIMEOUT`,
  `ERR_PINNED_HTTPS_NETWORK`; message carries the reason.

## Deviations from the plan (accepted; reflect them in 06 docs)

JS
- `react` stays in `peerDependencies` (template had it).
- Each `certificates` entry must be exactly one PEM block; a whole chain in one string is rejected.

iOS
- Per-request delegate via `session.data(for:delegate:)` (iOS 15+) instead of a session delegate + lock-guarded map.
- Host matching is case-insensitive (Android aligned in `e00fc5c`).
- Pins are matched against every certificate of the validated chain.
- SPKI header table extended with RSA 3072 and EC P-521; all 6 verified byte-for-byte against openssl. P-521 stays for
  CA keys; a P-521 *server* key fails the TLS handshake on both platforms (see e2e-results.md), so it left the e2e suite.

Android
- Pins are matched against the served chain **plus** the configured anchor that signed the top certificate (servers
  usually do not send the root; without this a CA pin would work on iOS but never on Android). The anchor is added
  only if its subject equals the top cert's issuer and the signature verifies.
- `Tls12SocketFactory` wrapper disables SSLv3 / TLSv1 / TLSv1.1 (still enabled by default on API 24–28).
- GET and HEAD never send a body (`doOutput` would silently turn them into POST).
- PEMs parsed with `CertificateFactory`; pin base64 via `android.util.Base64.NO_WRAP` (`java.util.Base64` needs API 26).
- PATCH rejected with `ERR_PINNED_HTTPS_NETWORK` ("PATCH is not supported on Android"): `HttpURLConnection` has no PATCH.

## What was verified and how

- JS: build, lint, 17 Jest tests pass; `./axios` subpath typechecks under `bundler` and `node16` resolution.
- iOS: `PinnedTrust.swift` compiled with `xcrun swiftc` and run against openssl certs for all 6 key types (pins equal
  openssl's; wrong pin / wrong anchor / bad PEM fail with the expected reasons). The module files only typechecked
  against a **stub** of ExpoModulesCore 58.2.1 signatures.
- Android: `PinningUtils.kt` + `PinnedClient.kt` compiled with the Kotlin compiler jar from the Gradle cache against
  stubs of the Android/Expo classes, 23 checks passed against a local TLS server on the **desktop JDK**.
  `ExpoPinnedHttpsModule.kt` was never compiled.
- Example: `npx tsc --noEmit -p example` passes; `expo-modules-autolinking resolve` lists the module once per
  platform. Metro bundling not checked.
- Test server smoke-tested with curl on all ports.

## Next step 1 — native build (plan 05, unfinished)

Toolchain present on this Mac: Xcode 27.2 with iOS 27.2 simulators (e.g. "iPhone 17"), Android SDK at
`~/Library/Android/sdk` (`ANDROID_HOME` unset — export it), AVD `Pixel_9_Pro`, Java 17 (sdkman), CocoaPods 1.17,
node 24.

```sh
cd example
npx expo prebuild --clean
npx expo run:ios --device "iPhone 17"
export ANDROID_HOME=~/Library/Android/sdk
npx expo run:android
```

Fix compile errors in `ios/` / `android/` with the smallest change that keeps the plan's behaviour; never change the
contract or error codes. Likely first failures:
- `ios/PinnedClient.swift`: `let result = PinnedResponse()` then assigning its `@Field` properties — needs `var`
  unless the `Field` setter is nonmutating.
- iOS: Record decoding of nested `[PinnedHostConfig]`; a throwing `Constructor` must surface as a JS error with code.
- Android: the `Class(PinnedClient::class) { Constructor …; AsyncFunction("request") Coroutine … }` DSL and Record
  imports in `ExpoPinnedHttpsModule.kt`.

## Next step 2 — e2e (plan 05 checklist)

```sh
scripts/make-test-certs.sh && node scripts/make-fixtures.mjs
node test-server/server.mjs                     # ports 8443–8447, 8449
xcrun simctl openurl booted 'pinnedhttps-example://autorun'
adb shell am start -a android.intent.action.VIEW -d 'pinnedhttps-example://autorun?host=10.0.2.2'
```

Read results: iOS `log stream --predicate 'subsystem == "com.facebook.react.log"'`, Android
`adb logcat -s ReactNativeJS`. Lines `[e2e] PASS|FAIL <case>: …`, then `[e2e] DONE`.
Default host: `127.0.0.1` on iOS simulator, `10.0.2.2` on the Android emulator.
Update the table in [docs/e2e-results.md](e2e-results.md) with what actually ran; never mark unrun rows as passing.
The cert selector from the plan was not built: each case uses fixed certs.

## Next step 3 — docs and publish (plan 06)

Follow [plan/06-docs-and-publish.md](plan/06-docs-and-publish.md). Also document:
- Blocked redirects resolve as the 3xx response (not followed, not an error).
- Android: `HttpURLConnection` uses the app-wide `CookieHandler` if the host app set one; "no cookies" then depends
  on the app.
- Timeouts are idle timeouts (connect + each read on Android, `timeoutInterval` on iOS), not total-request.
- One PEM per `certificates` entry. PATCH unsupported on Android.
- EC P-521 server keys unsupported on both platforms (TLS clients do not offer `ecdsa_secp521r1_sha512`).
- Minimums: iOS 16.4 (podspec), Android minSdk from the Expo template (24 per the Android implementer; verify).
  `00-overview.md` says iOS 15.1+: fix it to match.
- Host keys are case-insensitive; no IPv6 hosts (JS validation rejects `:`).
- Before the first publish: `npm pack --dry-run`, check the `expo-pinned-https` name is free on npm, `NPM_TOKEN`
  secret on GitHub.

## Known non-code items

- The first pushed version of this branch had commits authored with a work email; history was rewritten
  (`filter-branch`, force-push) to `VoidElle <lucadelc@gmail.com>`. GitHub may keep the old SHAs (76074a5,
  50d7acb, f3a1eb2, d2286a6, 1b83a4e) reachable by direct SHA until GitHub Support purges cached views.
- `npm audit` reports advisories from the dev-dependency install; not reviewed.
