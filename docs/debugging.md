# Debugging

## Native logs

Create the client with `debug: true` to log every request:

```ts
const client = createPinnedClient({ hosts, debug: true });
```

| | Where | Filter |
|---|---|---|
| iOS | Xcode console, Console.app | subsystem `ExpoSelfSignedHttps` |
| Android | Logcat | tag `ExpoSelfSignedHttps` (`adb logcat -s ExpoSelfSignedHttps`) |

With `debug` on you get method, URL, status, timing and trust decisions; on iOS also the negotiated TLS version and
cipher, and connect / handshake timings. Failed requests are logged even with `debug` off. Bodies and header values
are never logged.

Turn `debug` off in production builds: URLs can carry identifiers.

## Common failures

### `Cannot find native module 'ExpoSelfSignedHttps'`

The app runs in Expo Go, or the native app was not rebuilt after installing the package. Use a development build
and rebuild (`npx expo run:ios`, `npx expo run:android`).

### `ERR_SELF_SIGNED_HTTPS_BAD_URL`

- The URL host is not a key of `hosts`. Matching is exact: `192.168.1.10` and `device.local` are different hosts,
  even if they resolve to the same device.
- The URL starts with `http://`.
- Android emulator: the host machine is `10.0.2.2`, not `127.0.0.1`. Configure the host you actually call.

### `ERR_SELF_SIGNED_HTTPS_UNTRUSTED`

Read the reason in the message (see [Error handling](error-handling.md#reading-the-reason)):

| Reason contains | Meaning | Fix |
|-----------------|---------|-----|
| `pin mismatch: got X, expected one of Y` | The chain is anchored, but no key matches a pin | `X` is the pin the server presents: check whether its key was rotated; update the pins |
| `not anchored` / `Trust anchor for certification path not found` | The server's chain does not lead to any configured certificate | Fetch the server's current certificate (see [Certificates](certificates.md)) and compare |
| TLS / handshake error (`URLError -1200`, `SSLV3_ALERT_HANDSHAKE_FAILURE`) | TLS negotiation failed before trust was evaluated | The server needs TLS 1.2+, and its key must not be EC P-521 |

Also check the device clock: certificate validity dates are checked against it.

### `ERR_SELF_SIGNED_HTTPS_TIMEOUT`

`timeoutMs` is an idle timeout: it fires when nothing arrives for that long, not when the whole request takes
longer. Check that the phone is on the same network as the device, and that the device is awake.

### `ERR_SELF_SIGNED_HTTPS_NETWORK`

Connection refused, no route, Wi-Fi off. On Android, also `PATCH` (not supported). The reason in the message says
which.

### A 3xx response instead of the content

Redirects are not followed on purpose. Call the target URL directly, or follow the `location` header yourself if
its host is configured.
