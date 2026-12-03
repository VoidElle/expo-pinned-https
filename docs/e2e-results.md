# e2e results

Checklist: [plan/05-example-and-e2e.md](plan/05-example-and-e2e.md). Setup:

```sh
scripts/make-test-certs.sh && node scripts/make-fixtures.mjs
node test-server/server.mjs                       # all certs, ports 8443-8449
cd example && npx expo prebuild --clean && npx expo run:ios   # or run:android
xcrun simctl openurl booted 'pinnedhttps-example://autorun'   # or tap "Run all"
adb shell am start -a android.intent.action.VIEW -d 'pinnedhttps-example://autorun?host=10.0.2.2'
```

Each case logs `[e2e] PASS|FAIL <case>: ...` (iOS: `log stream --predicate 'subsystem == "com.facebook.react.log"'`
on the booted simulator; Android: `adb logcat -s ReactNativeJS`).

## 2026-12-03, macOS 27.2.1, Xcode 27.2, iOS 27.2 simulator "iPhone 17" / Android emulator `Pixel_9_Pro`

Native builds with `xcodebuild` (Debug, simulator) and `./gradlew :app:assembleDebug` after
`npx expo prebuild --clean`. iOS run started with "Run all" (`simctl openurl` shows a confirmation dialog); Android
with the `am start` autorun intent. Results read from the Metro log.

The first iOS run crashed on the second case: `NSGenericException: Task created in a session that has been
invalidated`. `sharedObjectWillRelease()` invalidated the URLSession when JS dropped the client, while a request was
still queued (`createPinnedClient(...).request(...)`). Fixed by invalidating only in `deinit`. The table is the run
after the fix.

| Case | iOS | Android |
|------|-----|---------|
| Native build | pass | pass |
| right anchor, no pins | pass (200) | pass (200) |
| right anchor, right pin | pass (200) | pass (200) |
| right anchor, wrong pin | pass (`UNTRUSTED`, pin mismatch) | pass (`UNTRUSTED`, pin mismatch) |
| unrelated anchor | pass (`UNTRUSTED`) | pass (`UNTRUSTED`) |
| CA as anchor, CA pin, CA-signed leaf | pass (200) | pass (200) |
| RSA 2048 / 3072 / 4096 with pin | pass (200) | pass (200) |
| EC P-256 / P-384 with pin | pass (200) | pass (200) |
| EC P-521 with pin | **fail**: `UNTRUSTED`, `URLError -1200` before the trust check | **fail**: `UNTRUSTED`, `SSLV3_ALERT_HANDSHAKE_FAILURE` |
| host not configured / `http://` | pass (`BAD_URL`) | pass (`BAD_URL`) |
| `/redirect` (302, not followed) | pass (302) | pass (302) |
| `/slow` with `timeoutMs: 2000` | pass (`TIMEOUT`) | pass (`TIMEOUT`) |
| axios `/status/404`, `/status/500` | pass | pass |
| axios `POST /echo` JSON | pass (200) | pass (200) |

P-521: the server refuses the ClientHello. A P-521 server key needs the `ecdsa_secp521r1_sha512` signature
scheme, and neither platform TLS client offers it. The case was then removed from the e2e suite (cert script, test
server, example app); P-521 server keys are documented as unsupported. Reproduced with
`openssl s_client -connect 127.0.0.1:8448 -sigalgs "ECDSA+SHA256:ECDSA+SHA384:RSA-PSS+SHA256:RSA+SHA256"`
(alert 40); with `-sigalgs ECDSA+SHA512` the handshake succeeds (port 8448 served the P-521 cert at the time). Platform limit, not a pinning bug: a P-521 *server*
key cannot be used. A P-521 key elsewhere in the chain (e.g. a CA) was not tested.

Rerun after removing the P-521 case (certs regenerated, Metro restarted with `--clear`): 17/17 pass on iOS and
17/17 on Android.
