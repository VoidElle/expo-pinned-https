# Error handling

## What rejects and what does not

`client.request` **resolves** for every HTTP response, whatever its status: check `res.status` yourself.
It **rejects** only when there is no HTTP response to give: bad URL, untrusted server, timeout, network failure.

`createPinnedClient` **throws** synchronously on a bad config: see [Config validation](api.md#config-validation).

## Error codes

The rejection is an `Error` with a `code`:

| Code | When | Typical cause |
|------|------|---------------|
| `ERR_SELF_SIGNED_HTTPS_BAD_URL` | URL not `https`, unparsable, or host not in `hosts` | Typo in the host, IP vs DNS name, `http://` URL |
| `ERR_SELF_SIGNED_HTTPS_UNTRUSTED` | Chain not anchored to the given certificates, pin mismatch, unsupported key, TLS handshake failure | Wrong or outdated certificate in the app, key rotated on the server, someone else answering on that address |
| `ERR_SELF_SIGNED_HTTPS_TIMEOUT` | No data for `timeoutMs` (default 60 s) | Device off or sleeping, wrong network |
| `ERR_SELF_SIGNED_HTTPS_NETWORK` | Any other transport failure | Connection refused, no route, Wi-Fi off, `PATCH` on Android |

## Reading the reason

The message carries the reason, after a `→ Caused by:` line added by Expo. For example:

```
Calling the 'request' function has failed
→ Caused by: cancelled [URLError -999] [trust: SPKI pin mismatch: got WZch…=, expected one of Vkzx…=]
```

The wording differs between iOS and Android. Branch on `code`, and use the message for logs and support only.

## Example

```ts
import type { SelfSignedHttpsErrorCode } from 'expo-self-signed-https';

async function readStatus() {
  try {
    const res = await client.request({ url: 'https://192.168.1.10/api/status', timeoutMs: 5_000 });
    if (res.status !== 200) throw new Error(`Device answered ${res.status}`);
    return JSON.parse(res.body);
  } catch (error) {
    switch ((error as { code?: SelfSignedHttpsErrorCode }).code) {
      case 'ERR_SELF_SIGNED_HTTPS_UNTRUSTED':
        // Not the device we know: do not retry blindly, do not fall back to plain fetch.
        console.warn('Untrusted device', (error as Error).message);
        throw error;
      case 'ERR_SELF_SIGNED_HTTPS_TIMEOUT':
      case 'ERR_SELF_SIGNED_HTTPS_NETWORK':
        // Device unreachable: retry later or ask the user to check the connection.
        return null;
      default:
        throw error; // ERR_SELF_SIGNED_HTTPS_BAD_URL is a bug in the app
    }
  }
}
```

Treat `ERR_SELF_SIGNED_HTTPS_UNTRUSTED` as a security signal, not a network glitch. Never react to it by retrying
with a client that trusts more.

## axios

`pinnedHttpsAdapter` turns the client's errors into the errors axios users expect:

| Client result | axios error |
|---------------|-------------|
| Status rejected by `validateStatus` | `ERR_BAD_REQUEST` (4xx) or `ERR_BAD_RESPONSE` (5xx), `error.response` set |
| `ERR_SELF_SIGNED_HTTPS_TIMEOUT` | `ECONNABORTED`, message `timeout of <n>ms exceeded` |
| Any other client error | `ERR_NETWORK`, message `Network Error` |

The original client error, with its `ERR_SELF_SIGNED_HTTPS_*` code, is on `error.cause`:

```ts
import axios from 'axios';

try {
  await api.get('/api/status');
} catch (error) {
  if (axios.isAxiosError(error) && (error.cause as { code?: string })?.code === 'ERR_SELF_SIGNED_HTTPS_UNTRUSTED') {
    // untrusted server
  }
}
```

`ERR_NOT_SUPPORT` means the request used something the adapter does not support (non-string body, binary
`responseType`): see [API reference](api.md#pinnedhttpsadapterclient).
