# Contributing

## Setup

```sh
git clone https://github.com/VoidElle/expo-self-signed-https.git
cd expo-self-signed-https
npm install
```

Native work needs macOS with Xcode (iOS) and the Android SDK with Java 17 (Android).

## Checks

Every change must keep these green (CI runs them on each pull request):

```sh
npm run build
npm run lint
npm test
```

Changes to `ios/` or `android/` must also build the example app and pass the end-to-end suite on both platforms:
see [Testing](testing.md). Say in the pull request which platforms you ran it on.

## Layout

```
src/index.ts                  createPinnedClient: config validation, request defaults
src/axios.ts                  pinnedHttpsAdapter (subpath export expo-self-signed-https/axios)
src/ExpoSelfSignedHttpsModule.ts  native module binding and the JS ⇄ native types
src/__tests__/                Jest tests, native module mocked
ios/PinnedClient.swift        URLSession client, per-request trust delegate
ios/PinnedTrust.swift         PEM parsing, SPKI hashing, trust evaluation (no Expo dependency)
android/…/PinnedClient.kt     HttpsURLConnection client, pin check
android/…/PinningUtils.kt     PEM parsing, anchor-only trust manager, SPKI hashing, error mapping
example/                      e2e app
scripts/                      test certificates, fixtures, README banner
test-server/                  local HTTPS server for e2e
```

## The JS ⇄ native contract

`src/ExpoSelfSignedHttpsModule.ts`, `ios/` and `android/` share one contract. Change all three together, or none:

- Native module `ExpoSelfSignedHttps`, shared object class `PinnedClient`.
- Constructor `{ hosts: { host, certificates, pins }[], debug }`; an invalid PEM throws
  `ERR_SELF_SIGNED_HTTPS_BAD_CONFIG`.
- `request({ url, method, headers, body, timeoutMs })` resolves `{ status, headers, body }` (header names
  lowercased) for every HTTP status.
- Rejection codes `ERR_SELF_SIGNED_HTTPS_BAD_URL`, `ERR_SELF_SIGNED_HTTPS_UNTRUSTED`, `ERR_SELF_SIGNED_HTTPS_TIMEOUT`,
  `ERR_SELF_SIGNED_HTTPS_NETWORK`, with the reason in the message.

A change to the trust rules must keep iOS and Android identical and update the [Security model](security-model.md).

## Rules

- Never log request or response bodies, or header values.
- Comments explain why, not what.
- Commit messages follow [Conventional Commits](https://www.conventionalcommits.org/) (`fix(ios): …`,
  `docs: …`).
- Generated test certificates and `example/fixtures.ts` are gitignored: never commit keys or certificates.
- User-facing changes get a line in [CHANGELOG.md](../CHANGELOG.md).
