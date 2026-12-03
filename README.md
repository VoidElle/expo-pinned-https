<div align="center">
  <img src="./assets/logo.svg" alt="Logo" height="200">
  <br>
  <h1>expo-pinned-https</h1>
  <p><em>HTTPS for Expo and React Native that trusts only the certificates you ship</em></p>
  <br>
  <a href="https://github.com/VoidElle/expo-pinned-https/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/VoidElle/expo-pinned-https/ci.yml?style=flat-square&label=CI" alt="CI"></a>
  <a href="https://github.com/VoidElle/expo-pinned-https/blob/main/LICENSE"><img src="https://img.shields.io/github/license/VoidElle/expo-pinned-https?style=flat-square" alt="license"></a>
  <img src="https://img.shields.io/badge/Expo%20SDK-58-000020?style=flat-square&logo=expo" alt="Expo SDK 58">
  <img src="https://img.shields.io/badge/iOS-%E2%89%A516.4-black?style=flat-square&logo=apple" alt="iOS 16.4+">
  <img src="https://img.shields.io/badge/Android-API%2024%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Android API 24+">
  <img src="https://img.shields.io/badge/TypeScript-strict-3178C6?style=flat-square&logo=typescript&logoColor=white" alt="TypeScript">
</div>

<br>

HTTPS client for Expo / React Native that trusts **only** the certificates you give it, and optionally pins their
public key (SPKI). It is made for hosts that the system trust store cannot verify: self-signed certificates and
IP-only hosts such as IoT devices on a local network or a device hotspot. iOS and Android, with an optional axios
adapter.

> [!WARNING]
> **Not for public internet hosts.** For a host with a certificate from a real CA, use the platform's normal TLS
> (`fetch`), and pin with Android Network Security Config or iOS `NSPinnedDomains` if you need pinning. This library
> never trusts system CAs and does not check the hostname (see [Trust rules](#trust-rules-)), which is the right
> trade for a device you ship certificates for, not for the open web.

## Features ✨

- 🔒 **Your certificates only**: system CAs are never trusted
- 📌 **Optional SPKI pins** over the validated chain (leaf, intermediate or anchor)
- 🏠 **Self-signed and IP-only hosts**: no hostname / SAN check
- 🚦 **Host allowlist**, `https` only, redirects not followed, TLS 1.2 minimum
- 🍪 **No cookies, no cache**
- 🧩 **axios adapter** (`expo-pinned-https/axios`)
- 🧭 **Same rules and error codes** on iOS and Android, with the refusal reason in the message

## Installation 📦

```sh
npx expo install expo-pinned-https
```

> [!IMPORTANT]
> The package contains native code: it needs a development build or `npx expo prebuild`. It does not work in
> Expo Go or on web.

Minimums: iOS 16.4, Android API 24 (Expo SDK 58).

## Quick start 🚀

```ts
import { createPinnedClient } from 'expo-pinned-https';

const client = createPinnedClient({
  hosts: {
    '192.168.1.10': {
      certificates: [DEVICE_CERT_PEM], // one PEM block per entry
      pins: ['base64-sha256-of-the-spki='], // optional
    },
  },
  debug: false, // optional: verbose native logs
});

const res = await client.request({
  url: 'https://192.168.1.10/api/status',
  method: 'GET', // default GET
  headers: { accept: 'application/json' },
  body: null, // string or null
  timeoutMs: 10_000, // 0 or unset = 60 s
});
// res: { status: number; headers: Record<string, string> (lowercased names); body: string }
```

`request` resolves for **every** HTTP status, 4xx and 5xx included. It rejects only on a transport failure, with
one of the [error codes](#error-codes).

### axios 🧩

`axios` (>= 1.6) is an optional peer dependency.

```ts
import axios from 'axios';
import { pinnedHttpsAdapter } from 'expo-pinned-https/axios';

const api = axios.create({ baseURL: 'https://192.168.1.10', adapter: pinnedHttpsAdapter(client) });
const { data } = await api.get('/api/status');
```

The adapter follows axios semantics: `validateStatus` decides which statuses reject. A timeout rejects with
`ECONNABORTED`; any other transport failure, trust failures included, rejects with `ERR_NETWORK`, and the pinned
client's error is on `error.cause`. Only string request bodies and `responseType` `json` or `text` are supported.

## Getting the certificate and the pin 🔑

Get the certificate the server sends:

```sh
openssl s_client -connect 192.168.1.10:443 -showcerts </dev/null
```

Copy each `-----BEGIN CERTIFICATE-----` … `-----END CERTIFICATE-----` block you want to trust into its own entry of
`certificates`.

> [!CAUTION]
> Check the fingerprint against a trusted source before you ship it: what you just downloaded is only as
> trustworthy as the network you downloaded it over.

Compute the pin (base64 SHA-256 of the SubjectPublicKeyInfo) of a certificate in `cert.pem`:

```sh
openssl x509 -in cert.pem -pubkey -noout | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | openssl enc -base64
```

## Trust rules 🔐

The same rules apply on iOS and Android:

- **Only the given certificates are trust anchors.** System CAs are never trusted by this client.
- The server chain must validate to one of those anchors: signature, validity dates, basic constraints.
- **Pins are optional**, per host. When given, at least one certificate of the validated chain (leaf,
  intermediate or the anchor) must have a SPKI SHA-256 equal to one pin.
- **Only configured hosts are allowed.** Exact match on the URL host, case-insensitive; any port. `https` only.
- **No hostname / SAN check.** iOS can only check the hostname with Apple's SSL policy, which rejects typical device
  certificates (validity over 825 days, no `serverAuth` extended key usage). Instead, trust is limited to the
  certificates you ship for that host, optionally narrowed by a pin, and requests can only go to the hosts you
  list. Consequence: any server holding the private key of a trusted certificate is accepted for every host that
  lists that certificate. Do not list a certificate for a host it does not belong to.
- **Redirects are not followed.** A 3xx resolves as a normal response; the caller decides what to do.
- TLS 1.2 minimum. No cookies sent or stored by the client, no cache.

Certificates are passed at runtime from JS. Whoever can change your JS (for example through an OTA update) can
change the trusted certificates: that is the same party that already controls the app.

## Error codes 🚨

`request` rejects with an error whose `code` is one of:

| Code | When |
|------|------|
| `ERR_PINNED_HTTPS_BAD_URL` | URL not `https`, unparsable, or host not in `hosts` |
| `ERR_PINNED_HTTPS_UNTRUSTED` | Chain not anchored to the given certificates, pin mismatch, unsupported key, TLS handshake failure |
| `ERR_PINNED_HTTPS_TIMEOUT` | The request timed out |
| `ERR_PINNED_HTTPS_NETWORK` | Any other transport failure (no route, connection refused, …) |

The message carries the reason, for example `SPKI pin mismatch: got X, expected one of Y`.

`createPinnedClient` throws a `TypeError` synchronously for a bad config: empty `hosts`, a host with a scheme, port,
path or whitespace, a certificate that is not exactly one PEM block, a pin that is not a base64 SHA-256. A PEM that
passes this check but is not a valid X.509 certificate throws `ERR_PINNED_HTTPS_BAD_CONFIG` from the native side.

## Debug logs 🔍

With `debug: true` the native side logs each request: method, URL, status, timing and trust decisions; on iOS also
the negotiated TLS version and cipher. Failed requests are logged always. Bodies and header values are never logged.

- iOS: `os.Logger`, subsystem `ExpoPinnedHttps` (Console.app or Xcode).
- Android: Logcat tag `ExpoPinnedHttps`.

## Certificate rotation 🔄

Ship the new certificate (and its pin) next to the old one in the same host entry. Remove the old one in a later
release, after the devices have switched to the new certificate.

## Limitations ⚠️

- String bodies only: no binary request or response bodies, no FormData, no streaming.
- No cancellation / `AbortSignal`, no mTLS (client certificates), no config plugin.
- Timeouts are idle timeouts, not a total-request deadline (Android: connect and each read; iOS:
  `timeoutInterval`).
- No IPv6 literal hosts (the host check rejects `:`).
- EC P-521 **server** keys do not work: neither platform's TLS client offers the `ecdsa_secp521r1_sha512`
  signature scheme, so the handshake fails with `ERR_PINNED_HTTPS_UNTRUSTED`. Use P-256, P-384 or RSA for the
  server key.
- Android: `PATCH` is not supported (`HttpURLConnection` has no PATCH); it rejects with `ERR_PINNED_HTTPS_NETWORK`.
- Android: `HttpURLConnection` uses the app-wide `CookieHandler` if the host app installed one. Without one, no
  cookies are kept.

## Development 🛠️

```sh
npm install
npm run build && npm run lint && npm test
```

End-to-end: [docs/e2e-results.md](docs/e2e-results.md) describes the example app, the local test server and how to
run every case on a simulator and an emulator.

## License 📄

MIT
