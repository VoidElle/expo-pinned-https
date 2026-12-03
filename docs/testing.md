# Testing

## Unit tests

```sh
npm install
npm run build && npm run lint && npm test
```

Jest runs the JS layer (`src/`) with the native module mocked: config validation, request defaults and the axios
adapter.

## End-to-end

The e2e suite runs the real native code against a local HTTPS server, on the iOS simulator and the Android emulator.
Requirements: macOS with Xcode and an iOS simulator, the Android SDK with an emulator, `openssl`, Node.

### 1. Certificates, fixtures and server

```sh
scripts/make-test-certs.sh       # test-server/certs/: one self-signed cert per key type, a CA and a CA-signed leaf
node scripts/make-fixtures.mjs   # example/fixtures.ts: PEM and pin of each cert
node test-server/server.mjs      # one HTTPS server per cert
```

Both outputs are generated and gitignored: never commit them. Ports:

| Port | Certificate |
|------|-------------|
| 8443 | RSA 2048 (also used by the trust, URL, redirect, timeout and axios cases) |
| 8444 | RSA 3072 |
| 8445 | RSA 4096 |
| 8446 | EC P-256 |
| 8447 | EC P-384 |
| 8449 | Leaf signed by the test CA |

Each server answers `/json`, `/redirect` (302), `/slow` (delayed answer), `/status/<code>` and `POST /echo`.

### 2. Build and start the example app

```sh
cd example
npx expo prebuild --clean
npx expo run:ios       # or: npx expo run:android
```

Metro must watch files: start it without `CI=1`, and after regenerating the fixtures restart it with
`npx expo start --clear`, or the app keeps the old pins.

### 3. Run the cases

Tap **Run all** in the app, or open the autorun link:

```sh
xcrun simctl openurl booted 'selfsignedhttps-example://autorun'
adb shell am start -a android.intent.action.VIEW -d 'selfsignedhttps-example://autorun?host=10.0.2.2'
```

iOS asks to confirm the link. The host defaults to `127.0.0.1` on the iOS simulator and `10.0.2.2` on the Android
emulator (the host machine as seen from the emulator).

### 4. Read the results

Each case logs `[e2e] PASS|FAIL <case>: <status or error code>`, then the error reason on a `→ Caused by:` line, and
the run ends with `[e2e] DONE`. The lines appear in the Metro terminal, and also in:

- iOS: `log stream --predicate 'subsystem == "com.facebook.react.log"'`
- Android: `adb logcat -s ReactNativeJS`

### Cases

| Case | Expected |
|------|----------|
| right anchor, no pins | 200 |
| right anchor, right pin | 200 |
| right anchor, wrong pin | `ERR_SELF_SIGNED_HTTPS_UNTRUSTED` (pin mismatch) |
| unrelated anchor | `ERR_SELF_SIGNED_HTTPS_UNTRUSTED` |
| CA anchor + CA pin, CA-signed leaf | 200 |
| RSA 2048 / 3072 / 4096, EC P-256 / P-384, each with its pin | 200 |
| host not configured | `ERR_SELF_SIGNED_HTTPS_BAD_URL` |
| `http://` URL | `ERR_SELF_SIGNED_HTTPS_BAD_URL` |
| `/redirect` | 302, not followed |
| `/slow` with `timeoutMs: 2000` | `ERR_SELF_SIGNED_HTTPS_TIMEOUT` |
| axios `/status/404`, `/status/500` | `ERR_BAD_REQUEST`, `ERR_BAD_RESPONSE` |
| axios `POST /echo` JSON | 200 |

There is no EC P-521 case: neither platform's TLS client offers the `ecdsa_secp521r1_sha512` signature scheme, so a
P-521 server key cannot complete the handshake (see Limitations in the README).
