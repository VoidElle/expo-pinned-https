# expo-pinned-https — plan overview

HTTPS client for Expo / React Native that trusts **only** the certificates the app provides and optionally pins
their SPKI. Target: self-signed certificates and IP-only hosts (IoT devices, local hotspots). iOS + Android,
optional axios adapter. MIT, published on npm.

Reference implementation (private, iOS only): a URLSession-based Expo module written for an IoT device local REST API.
This library generalises it. **No vendor names, IPs, certificates or pins from that project go in this repo.**

## Work items

| File | Scope | Depends on |
|------|-------|------------|
| [01-scaffold.md](01-scaffold.md) | Expo module skeleton, package.json, tooling | — |
| [02-js.md](02-js.md) | `createPinnedClient`, config validation, axios adapter, Jest tests | 01 |
| [03-ios.md](03-ios.md) | Swift native client | 01 |
| [04-android.md](04-android.md) | Kotlin native client | 01 |
| [05-example-and-e2e.md](05-example-and-e2e.md) | Example app, test certificates, local HTTPS test server, manual e2e checklist | 02, 03, 04 |
| [06-docs-and-publish.md](06-docs-and-publish.md) | README, CHANGELOG, npm publish workflow | 02–05 |

02, 03 and 04 touch disjoint folders (`src/`, `ios/`, `android/`) and can run in parallel.

## Decisions

1. **Certificates are passed at runtime from JS**, not through a config plugin. PEM certificates are public data.
   No prebuild step, no Info.plist / `res/raw` handling. Trade-off: an OTA update can change the pins (whoever
   controls OTA already controls the app's JS). A config plugin is a possible later addition, not v1.
2. **Android uses native code** (`HttpsURLConnection` + `SSLContext` from a `KeyStore` of the given certificates via
   `TrustManagerFactory`), **not** Network Security Config: NSC is app-global, collides with the app's own
   `network_security_config.xml`, and cannot report why a connection was refused. No OkHttp dependency.
3. **Same trust rules on both platforms:**
   - Only the provided certificates are trust anchors (system CAs are never trusted by this client).
   - The chain must validate to one of those anchors (basic X.509: signature, validity dates, basic constraints).
   - `pins` optional per host: when given, at least one certificate of the **validated chain** must have a
     base64 SHA-256 SPKI matching one pin.
   - Only configured hosts are allowed (exact match on URL host; port free). `https` only.
   - **No hostname / SAN check.** iOS can only check it with Apple's SSL policy, which rejects typical IoT
     certificates (validity > 825 days, no `serverAuth` EKU). Anchor-only trust + optional pin + host allowlist
     replaces hostname verification. Documented in the README as the threat model.
   - Redirects blocked. TLS 1.2 minimum. No cookies, no cache (ephemeral session).
4. **One native SharedObject per client** (`PinnedClient`), owning its `URLSession` / `SSLSocketFactory`.
   No global native state. Trust-failure reasons are tracked per task, not in a global map.

## Public API (v1)

```ts
import { createPinnedClient } from "expo-pinned-https";
import { pinnedHttpsAdapter } from "expo-pinned-https/axios"; // axios is an optional peer dependency

const client = createPinnedClient({
  hosts: {
    "192.168.1.10": { certificates: [PEM], pins: ["base64-sha256-spki="] /* optional */ },
  },
  debug: false, // optional: verbose native logs (os.Logger subsystem / Logcat tag "ExpoPinnedHttps")
});

const res = await client.request({ url, method, headers, body, timeoutMs });
// res: { status: number; headers: Record<string, string> /* lowercased keys */; body: string }

const api = axios.create({ adapter: pinnedHttpsAdapter(client) });
```

`request` resolves for **every** HTTP status (status handling is the caller's / axios' job).
It rejects only on transport failure.

### Error codes (native reject `code`, same on both platforms)

| Code | When |
|------|------|
| `ERR_PINNED_HTTPS_BAD_URL` | Not `https`, unparsable, or host not in `hosts` |
| `ERR_PINNED_HTTPS_UNTRUSTED` | Chain not anchored to the given certificates, pin mismatch, unsupported key |
| `ERR_PINNED_HTTPS_TIMEOUT` | Request timed out |
| `ERR_PINNED_HTTPS_NETWORK` | Any other transport failure (no route, connection refused, redirect blocked, …) |

The message carries the reason, e.g. `SPKI pin mismatch: got X, expected one of Y`.

JS-side config errors throw `TypeError` synchronously from `createPinnedClient`.

### Non-goals (v1)

Binary request/response bodies, FormData, streaming, cancellation / `AbortSignal`, mTLS, cookies, following
redirects, config plugin, Expo Go (native module ⇒ dev client / prebuild only), web.

## Conventions

- TypeScript strict. Package created with `create-expo-module` (standalone, not `--local`).
- Swift: Expo Modules API definition DSL (`Module`, `Class`, `SharedObject`). Kotlin: same.
- Minimum: iOS 16.4 (podspec, from the Expo SDK 58 template), Android API 24 (Expo SDK 58 default).
- Logs: never log request/response bodies or header values; log URL, status, timings, trust reasons.
- Comments only for the *why*.
- Each work item ends with its own checks passing (`npm run build`, `npm run lint`, `npm test`, and the native
  build check named in its file).
