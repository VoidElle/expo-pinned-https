# Limitations

## Not supported

- Binary request or response bodies, `FormData`, streaming: bodies are UTF-8 strings.
- Cancellation (`AbortSignal`).
- Client certificates (mTLS).
- Following redirects (by design: see [Security model](security-model.md)).
- A config plugin: certificates are passed from JS at runtime.
- Expo Go and web.
- IPv6 literal hosts: host keys cannot contain `:`.
- EC P-521 **server** keys: neither platform's TLS client offers the `ecdsa_secp521r1_sha512` signature scheme, so
  the handshake fails with `ERR_SELF_SIGNED_HTTPS_UNTRUSTED`. Use P-256, P-384 or RSA for the server key.

## Timeouts

`timeoutMs` is an idle timeout, not a total-request deadline:

- Android: applied to the connection and to each read.
- iOS: `URLRequest.timeoutInterval`, reset whenever data arrives.

A server that keeps sending slowly is never timed out.

## Android

- `PATCH` is not supported (`HttpURLConnection` has no PATCH): it rejects with `ERR_SELF_SIGNED_HTTPS_NETWORK`.
- `GET` and `HEAD` never send a body.
- `HttpURLConnection` uses the app-wide `CookieHandler` if the app installed one (`CookieHandler.setDefault`).
  Without one, no cookies are kept.
- Response bodies that are not valid UTF-8 get `U+FFFD` for the invalid bytes (iOS returns `''`).

## Platform minimums

iOS 16.4 and Android API 24, from Expo SDK 58. The podspec also declares tvOS 16.4, which has never been built or
tested.
