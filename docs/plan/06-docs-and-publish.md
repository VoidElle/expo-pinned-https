# 06 — Docs and publish

## README.md

- One-paragraph what/why; when **not** to use it (public internet hosts with a real CA ⇒ use the platform's
  normal TLS or NSC / ATS pinning instead).
- Install (`npx expo install expo-pinned-https`), dev client / prebuild required, Expo Go unsupported.
- Quick start: `createPinnedClient`, `request`, axios adapter.
- Getting a pin (openssl one-liner) and getting the server certificate
  (`openssl s_client -connect host:port -showcerts </dev/null`).
- **Threat model / trust rules** (copy from overview decision 3): anchors-only, optional pins over the chain,
  host allowlist, **no hostname/SAN check and why**, redirects blocked, TLS ≥ 1.2.
- Error codes table.
- Limitations (non-goals list, Android PATCH note from 04).
- Certificate rotation: ship the new cert + pin alongside the old one, remove the old one after devices rotate.

## CHANGELOG.md

`## 0.1.0` with the feature list.

## Publish workflow

`.github/workflows/ci.yml`: on PR / push — `npm ci`, `npm run build`, `npm run lint`, `npm test`.
`.github/workflows/publish.yml`: on tag `v*` — same checks, then `npm publish --provenance --access public`
with `permissions: id-token: write`, token from `secrets.NPM_TOKEN`.

Before the first publish (manual, by the maintainer): `npm pack --dry-run` and inspect the file list; check the
`expo-pinned-https` name is free on npm.
