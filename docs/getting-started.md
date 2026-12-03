# Getting started

## Requirements

| | Minimum |
|---|---|
| Expo SDK | 58 |
| iOS | 16.4 |
| Android | API 24 |

The package contains native code. It needs a [development build](https://docs.expo.dev/develop/development-builds/introduction/)
or `npx expo prebuild`. It does not work in Expo Go or on web.

## Install

```sh
npx expo install expo-self-signed-https
```

Then rebuild the native app (`npx expo run:ios`, `npx expo run:android`, or a new EAS build).

> [!NOTE]
> **React Native without Expo:** run `npx install-expo-modules@latest` first
> ([guide](https://docs.expo.dev/bare/installing-expo-modules/)), then install this package and `pod install`.
> Built for React Native 0.88 (Expo SDK 58). Only tested in an Expo app.

## First request

You need the server's certificate in PEM form. [Certificates and pins](certificates.md) shows how to get it and
how to compute a pin.

```ts
import { createPinnedClient } from 'expo-self-signed-https';

const DEVICE_CERT = `-----BEGIN CERTIFICATE-----
MIIB...
-----END CERTIFICATE-----`;

const client = createPinnedClient({
  hosts: {
    '192.168.1.10': { certificates: [DEVICE_CERT] },
  },
});

const res = await client.request({ url: 'https://192.168.1.10/api/status' });
if (res.status === 200) {
  const status = JSON.parse(res.body);
}
```

Create the client once (for example at module level or in a context) and reuse it: each client owns its native
session.

`request` resolves for every HTTP status, 4xx and 5xx included. It rejects only when the request could not be
made or the server was not trusted: see [Error handling](error-handling.md).

## Adding a pin

A pin narrows trust to one public key of the chain. With a pin, a certificate re-issued with a new key is refused
even if it is signed by the same anchor.

```ts
const client = createPinnedClient({
  hosts: {
    '192.168.1.10': {
      certificates: [DEVICE_CERT],
      pins: ['WZch4Wd4ewtkGbp8uiz3xjyQSvplHsKyzldTSAsGD8w='],
    },
  },
});
```

## With axios

`axios` (>= 1.6) is an optional peer dependency. Install it in the app, then:

```ts
import axios from 'axios';
import { pinnedHttpsAdapter } from 'expo-self-signed-https/axios';

const api = axios.create({
  baseURL: 'https://192.168.1.10',
  adapter: pinnedHttpsAdapter(client),
  timeout: 10_000,
});

const { data } = await api.get('/api/status'); // JSON parsed by axios
```

## Next

- [API reference](api.md)
- [Security model](security-model.md): read it before shipping.
