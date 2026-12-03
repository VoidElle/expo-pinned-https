# 04 — Android native client (Kotlin)

Owns `android/` only. Read [00-overview.md](00-overview.md) first. The JS ⇄ native contract is defined in
[02-js.md](02-js.md) (`ExpoPinnedHttpsModule.ts` section): implement exactly that. Behaviour and error codes must
match the iOS client ([03-ios.md](03-ios.md)).

## Design

- `ExpoPinnedHttpsModule : Module` with `Name("ExpoPinnedHttps")` and
  `Class(PinnedClient::class) { Constructor { config: PinnedClientConfig -> … }; AsyncFunction("request") Coroutine { … } }`.
  Config / request as Expo `Record` classes.
- `PinnedClient : SharedObject` holds, per host:
  - `SSLSocketFactory` from `SSLContext.getInstance("TLS")` initialised with the `X509TrustManager` of a
    `TrustManagerFactory` (default algorithm) over a `KeyStore` (`KeyStore.getDefaultType()`, empty, then
    `setCertificateEntry` for each PEM parsed with `CertificateFactory.getInstance("X.509")`).
    This is the platform's PKIX validation with only our anchors; do **not** hand-write a TrustManager.
  - pin set.
  - Constructor throws a `CodedException` `ERR_PINNED_HTTPS_BAD_CONFIG` if a PEM does not parse.
- `request` on `Dispatchers.IO`:
  - `ERR_PINNED_HTTPS_BAD_URL` unless `https` and host configured.
  - `HttpsURLConnection`: `sslSocketFactory` = host factory; `hostnameVerifier` = accepts only when
    `hostname == configured host` (see overview: no SAN check, identical to iOS);
    `instanceFollowRedirects = false`; `useCaches = false`; connect + read timeout = `timeoutMs` or 60 000;
    method via `requestMethod` (`HttpURLConnection` has no PATCH: reject it with `ERR_PINNED_HTTPS_NETWORK`
    "PATCH is not supported on Android"; 06 documents it); headers; UTF-8 body with `doOutput` when body non-null.
  - after `connect()`, if pins: SHA-256 base64 of `cert.publicKey.encoded` (already SPKI DER) for each
    `serverCertificates` entry; none matching ⇒ disconnect and `ERR_PINNED_HTTPS_UNTRUSTED`
    "SPKI pin mismatch: got …, expected one of …". Check **before** writing the body.
  - read `responseCode`; body from `inputStream`, or `errorStream` for ≥ 400 (may be null ⇒ ""); headers from
    `headerFields` (skip null key = status line), lowercased keys, multi-values joined with `", "`.
  - always `disconnect()` in `finally`.
- Error mapping: `SocketTimeoutException` ⇒ `ERR_PINNED_HTTPS_TIMEOUT`; `SSLHandshakeException`,
  `SSLPeerUnverifiedException`, `CertificateException` in the cause chain ⇒ `ERR_PINNED_HTTPS_UNTRUSTED`
  (message includes the root cause message); other `IOException` ⇒ `ERR_PINNED_HTTPS_NETWORK`.
- Logging: `Log` tag `ExpoPinnedHttps`; errors always, per-request lines only when `debug`. Never log header values
  or bodies.
- No new Gradle dependencies (coroutines come with expo-modules-core).

## Verification

- `cd android && ./gradlew compileDebugKotlin` cannot run standalone for a library without a host app; build is
  verified in 05 via the example app. If no host app is available yet, at least run `kotlinc`-free checks:
  review imports against the Expo Modules API, and state clearly what could not be compiled.

Do not touch `src/`, `ios/`, `docs/`.
