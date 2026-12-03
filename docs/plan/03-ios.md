# 03 — iOS native client (Swift)

Owns `ios/` only. Read [00-overview.md](00-overview.md) first. The JS ⇄ native contract is defined in
[02-js.md](02-js.md) (`ExpoPinnedHttpsModule.ts` section): implement exactly that.

Reference implementation to port (read-only, do **not** copy vendor names, IPs, certificate names or pins):
`/Volumes/NVME-Ext/Development/Work/wla-monorepo/modules/vestel-tls/ios/VestelTlsModule.swift` and
`VestelTlsConstants.swift` (SPKI header table).

## Design

- `ExpoPinnedHttpsModule: Module` with `Name("ExpoPinnedHttps")` and
  `Class(PinnedClient.self) { Constructor { (config: PinnedClientConfig) in … }; AsyncFunction("request") { … } }`.
- `PinnedClient: SharedObject` holds:
  - per host: `[SecCertificate]` anchors (parsed once in the constructor) and `Set<String>` pins.
  - its own `URLSession` (`.ephemeral`, `tlsMinimumSupportedProtocolVersion = .TLSv12`, delegate below).
  - Constructor throws an Expo `Exception` (code `ERR_PINNED_HTTPS_BAD_CONFIG`) if a PEM cannot be decoded
    (strip header/footer/whitespace, base64-decode, `SecCertificateCreateWithData`).
  - invalidate the session in `sharedObjectWillRelease` / deinit (`finishTasksAndInvalidate`).
- `request`: reject `ERR_PINNED_HTTPS_BAD_URL` unless `https` and host is configured. Build `URLRequest`
  (method, headers, UTF-8 body, `timeoutInterval = timeoutMs > 0 ? timeoutMs/1000 : 60`). Resolve
  `{ status, headers (lowercased keys), body (UTF-8, "" if nil/undecodable) }` for any HTTP status.
- Trust delegate (task-level `didReceive challenge`):
  - non-`ServerTrust` method, or host not configured ⇒ cancel.
  - `SecTrustSetPolicies(trust, SecPolicyCreateBasicX509())`, `SecTrustSetAnchorCertificates(host anchors)`,
    `SecTrustSetAnchorCertificatesOnly(true)`, `SecTrustEvaluateWithError`.
  - pins (if any): compute SPKI SHA-256 for **every** cert in `SecTrustCopyCertificateChain` (after evaluation);
    pass if any matches. SPKI = DER header for (key type, size) + `SecKeyCopyExternalRepresentation`.
    Header table: RSA 2048 / 3072 / 4096, EC P-256 / P-384 / P-521. Unknown key type in the chain is skipped
    for pin matching (not an error by itself); no match at all ⇒ fail with reason listing got/expected.
  - on failure: store the reason **per task** (e.g. dictionary keyed by `task.taskIdentifier` guarded by a lock,
    removed on completion), cancel the challenge.
- Redirects: `willPerformHTTPRedirection` ⇒ `completionHandler(nil)`. The 3xx response then resolves normally
  as a response (axios / caller sees the 3xx). Document this.
- Error mapping in completion: `.timedOut` ⇒ `ERR_PINNED_HTTPS_TIMEOUT`; `.cancelled` with a stored trust
  reason, or `.secureConnectionFailed`, `.serverCertificate*` ⇒ `ERR_PINNED_HTTPS_UNTRUSTED`; else
  `ERR_PINNED_HTTPS_NETWORK`. Message = `localizedDescription [URLError n]` + ` [trust: reason]` when present.
- Logging: `os.Logger(subsystem: "ExpoPinnedHttps", category: "https")`. Errors always; per-request lines and
  `didFinishCollecting metrics` only when `debug` is true. Never log headers values or bodies.
- Podspec: name `ExpoPinnedHttps`, real summary/homepage/author/source (`git: https://github.com/VoidElle/expo-pinned-https.git`,
  tag `v#{s.version}` read from package.json), platform as the template sets.

## Verification

- SPKI header table: generate one self-signed cert per key type with openssl, compute the expected pin with
  `openssl x509 -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64`, and
  check each header byte sequence equals the DER prefix of
  `openssl x509 -pubkey -noout | openssl pkey -pubin -outform der` (prefix length = total − raw key length).
  Record the commands and the result in a comment above the table.
- Compile check: `xcrun swiftc -parse` is not enough because of ExpoModulesCore; build happens in 05 via the
  example app. At minimum run `swiftc -typecheck` on a standalone copy of the pure helpers (PEM parsing,
  SPKI header table) if ExpoModulesCore is unavailable, and state what could not be compiled.

Do not touch `src/`, `android/`, `docs/`.
