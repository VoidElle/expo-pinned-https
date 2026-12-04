<div align="center">
  <img src="./assets/banner.png" alt="expo-self-signed-https: accept the certificates the OS rejects, but only the ones you ship" width="640">
  <br><br>
  <a href="https://github.com/VoidElle/expo-self-signed-https/actions/workflows/ci.yml"><img src="https://img.shields.io/github/actions/workflow/status/VoidElle/expo-self-signed-https/ci.yml?style=flat-square&label=CI" alt="CI"></a>
  <a href="https://github.com/VoidElle/expo-self-signed-https/blob/main/LICENSE"><img src="https://img.shields.io/github/license/VoidElle/expo-self-signed-https?style=flat-square" alt="license"></a>
  <img src="https://img.shields.io/badge/Expo%20SDK-58-000020?style=flat-square&logo=expo" alt="Expo SDK 58">
  <img src="https://img.shields.io/badge/iOS-%E2%89%A516.4-black?style=flat-square&logo=apple" alt="iOS 16.4+">
  <img src="https://img.shields.io/badge/Android-API%2024%2B-3DDC84?style=flat-square&logo=android&logoColor=white" alt="Android API 24+">
  <img src="https://img.shields.io/badge/TypeScript-strict-3178C6?style=flat-square&logo=typescript&logoColor=white" alt="TypeScript">
</div>

<br>

HTTPS client for Expo / React Native that trusts **only** the certificates you ship, with optional public-key
pins. Made for hosts the system trust store cannot verify: self-signed certificates and IP-only hosts, such as IoT
devices on a local network or a device hotspot. iOS and Android, with an optional axios adapter.

> [!IMPORTANT]
> **Why you need it:** iOS and Android reject these certificates on their own. With `fetch` or axios the TLS
> handshake is aborted as soon as the server presents its certificate, and the request fails at once with a generic
> `Network request failed`, before any HTTP exchange. JavaScript has no option to accept the certificate.
>
> The obvious workaround, native code that accepts every certificate, is not an option for a store app: Google Play
> flags an `X509TrustManager` that trusts everything and a `HostnameVerifier` that always returns `true`, and can block
> your updates until they are removed. It would also trust anyone answering on that address. This library accepts
> only the certificates you ship.

> [!WARNING]
> **Not for public internet hosts.** It never trusts system CAs and does not check the hostname. Read the security
> model in the [documentation](docs/README.md) before shipping.

## Features ✨

- 🔒 **Your certificates only**: system CAs are never trusted
- 📌 **Optional SPKI pins** over the validated chain
- 🏠 **Self-signed and IP-only hosts**
- 🚦 **Host allowlist**, `https` only, redirects not followed, TLS 1.2 minimum
- 🧩 **axios adapter**
- 🧭 **Same rules and error codes** on iOS and Android

## Install 📦

```sh
npx expo install expo-self-signed-https
```

Needs a development build (`npx expo prebuild`): not available in Expo Go.

## Quick start 🚀

```ts
import { createPinnedClient } from 'expo-self-signed-https';

const client = createPinnedClient({
  hosts: { '192.168.1.10': { certificates: [DEVICE_CERT_PEM] } },
});

const res = await client.request({ url: 'https://192.168.1.10/api/status' });
```

## Documentation 📖

Everything else (API, error handling, certificates and pins, security model, debugging, limitations, testing,
contributing) is in the **[documentation index](docs/README.md)**.
