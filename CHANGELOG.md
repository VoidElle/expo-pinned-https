# Changelog

## 0.1.0

First release.

- `createPinnedClient({ hosts, debug })`: HTTPS client that trusts only the given PEM certificates per host, with
  optional SPKI SHA-256 pins over the validated chain.
- `client.request({ url, method, headers, body, timeoutMs })`: resolves for every HTTP status, rejects with
  `ERR_SELF_SIGNED_HTTPS_BAD_URL`, `ERR_SELF_SIGNED_HTTPS_UNTRUSTED`, `ERR_SELF_SIGNED_HTTPS_TIMEOUT` or
  `ERR_SELF_SIGNED_HTTPS_NETWORK`.
- `expo-self-signed-https/axios`: `pinnedHttpsAdapter(client)`.
- Host allowlist, `https` only, redirects not followed, TLS 1.2 minimum, no cookies, no cache.
- iOS: `URLSession` with a per-request trust delegate. Android: `HttpsURLConnection` with a per-host `SSLContext`.
- Config validated in JS (`TypeError`) and natively (`ERR_SELF_SIGNED_HTTPS_BAD_CONFIG`).
