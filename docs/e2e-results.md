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

## 2026-12-03, macOS 27.2.1, Xcode 27.2, iOS 27.2 simulator / Android emulator `Pixel_9_Pro`

Not run. In the session that set up this item, the agent's permission rules denied `npx expo prebuild*` and
`npx expo run*`. Without prebuild there is no native project, so there is no native build and no app to run.
Done in that session: certificates, test server (smoke-tested with curl: `/json`, `/redirect`, `/status/500` and
`POST /echo` answer as expected on all ports), fixtures (the pins from Node `crypto` match the openssl pins), and
the example app (typecheck with `tsc --noEmit` passes).

| Case | iOS | Android |
|------|-----|---------|
| Native build (`expo prebuild --clean` + `expo run:*`) | not run: prebuild denied | not run: prebuild denied |
| right anchor, no pins | not run: no build | not run: no build |
| right anchor, right pin | not run: no build | not run: no build |
| right anchor, wrong pin | not run: no build | not run: no build |
| unrelated anchor | not run: no build | not run: no build |
| CA as anchor, CA pin, CA-signed leaf | not run: no build | not run: no build |
| RSA 2048 / 3072 / 4096 with pin | not run: no build | not run: no build |
| EC P-256 / P-384 / P-521 with pin | not run: no build | not run: no build |
| host not configured / `http://` | not run: no build | not run: no build |
| `/redirect` (302, not followed) | not run: no build | not run: no build |
| `/slow` with `timeoutMs: 2000` | not run: no build | not run: no build |
| axios `/status/404`, `/status/500` | not run: no build | not run: no build |
| axios `POST /echo` JSON | not run: no build | not run: no build |
