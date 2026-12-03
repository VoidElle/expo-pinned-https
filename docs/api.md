# API reference

## `createPinnedClient(config)`

```ts
import { createPinnedClient } from 'expo-self-signed-https';

function createPinnedClient(config: PinnedClientConfig): PinnedClient;
```

Creates a client with its own native HTTPS session. Throws synchronously on a bad config (see
[Config validation](#config-validation)).

### `PinnedClientConfig`

| Field | Type | Description |
|-------|------|-------------|
| `hosts` | `Record<string, PinnedHostConfig>` | Allowed hosts and their trust settings. Must not be empty. |
| `debug` | `boolean` (optional, default `false`) | Verbose native logs: see [Debugging](debugging.md). |

Host keys are a bare host: an IPv4 address or a DNS name, no scheme, port, path or whitespace. Matching against the
URL host is exact and case-insensitive; any port is allowed.

### `PinnedHostConfig`

| Field | Type | Description |
|-------|------|-------------|
| `certificates` | `string[]` | PEM certificates, one `-----BEGIN CERTIFICATE-----` block per entry. The only trust anchors for this host. At least one. |
| `pins` | `string[]` (optional) | Base64 SHA-256 of a SubjectPublicKeyInfo (44 characters, ending in `=`). When given, at least one certificate of the validated chain must match one pin. |

### Config validation

`createPinnedClient` throws a `TypeError` when:

- `hosts` is missing or empty;
- a host key is empty or contains `/`, `:` or whitespace (so no scheme, port, path, or IPv6 literal);
- a host has no certificates, or an entry is not exactly one PEM block (a whole chain in one string is refused);
- a pin is not a base64 SHA-256.

A PEM that passes this check but is not a valid X.509 certificate makes the native side throw an error with code
`ERR_SELF_SIGNED_HTTPS_BAD_CONFIG`.

## `client.request(req)`

```ts
request(req: PinnedRequest): Promise<PinnedResponse>;
```

### `PinnedRequest`

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `url` | `string` | | Absolute `https://` URL. Its host must be in `hosts`. |
| `method` | `string` | `'GET'` | HTTP method. `PATCH` is not supported on Android. |
| `headers` | `Record<string, string>` | `{}` | Request headers. |
| `body` | `string \| null` | `null` | Request body, sent as UTF-8. Never sent with `GET` or `HEAD` on Android. |
| `timeoutMs` | `number` | `0` | Idle timeout in milliseconds. `0` = 60 s. |

### `PinnedResponse`

| Field | Type | Description |
|-------|------|-------------|
| `status` | `number` | HTTP status. |
| `headers` | `Record<string, string>` | Response headers, names lowercased. |
| `body` | `string` | Response body decoded as UTF-8. A body that is not valid UTF-8 becomes `''` on iOS, and has its invalid bytes replaced by `U+FFFD` on Android. |

The promise resolves for every HTTP status. A 3xx is returned as is: redirects are not followed. It rejects with
one of the codes in [Error handling](error-handling.md).

## `pinnedHttpsAdapter(client)`

```ts
import { pinnedHttpsAdapter } from 'expo-self-signed-https/axios';

function pinnedHttpsAdapter(client: PinnedClient): AxiosAdapter;
```

An axios adapter that sends every request through `client`.

- Status handling follows axios: `validateStatus` decides which statuses reject (`ERR_BAD_REQUEST` for 4xx,
  `ERR_BAD_RESPONSE` for 5xx, with `error.response` set).
- `timeout` maps to `timeoutMs`.
- Request `data` must be a string or absent: axios serialises plain objects to JSON before the adapter runs, so
  `api.post(url, { a: 1 })` works. `FormData`, `Blob` and `ArrayBuffer` reject with `ERR_NOT_SUPPORT`.
- `responseType` must be `json` (default) or `text`; others reject with `ERR_NOT_SUPPORT`.
- Transport errors: see [axios errors](error-handling.md#axios).

## Types

All types are exported from `expo-self-signed-https`:

`PinnedClientConfig`, `PinnedHostConfig`, `PinnedClient`, `PinnedRequest`, `PinnedResponse`,
`SelfSignedHttpsErrorCode` (`'ERR_SELF_SIGNED_HTTPS_BAD_URL' | 'ERR_SELF_SIGNED_HTTPS_UNTRUSTED' | 'ERR_SELF_SIGNED_HTTPS_TIMEOUT' |
'ERR_SELF_SIGNED_HTTPS_NETWORK'`).
