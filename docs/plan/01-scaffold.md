# 01 — Scaffold

Goal: an empty but buildable Expo module at the repo root, with the structure 02/03/04 fill in.

## Steps

1. Generate with `npx create-expo-module@latest` (standalone module) in a temp folder, package name
   `expo-pinned-https`, native module name `ExpoPinnedHttps`, Android package `expo.modules.pinnedhttps`.
   Copy the result to the repo root, keeping the existing `LICENSE` (MIT) and `.git`.
2. Remove template demo code: the WebView/native view, `hello`, `setValueAsync`, `onChange` event, demo constants.
   Keep an empty `Module` definition named `ExpoPinnedHttps` on both platforms so they compile.
3. `expo-module.config.json`: `platforms: ["apple", "android"]`, module class names as generated.
4. `package.json`:
   - `peerDependencies`: `expo`, `react-native`, `axios` (`>=1.6`), with `peerDependenciesMeta.axios.optional: true`.
   - `exports`: `.` → `build/index.js` (+ types), `./axios` → `build/axios.js` (+ types), `./package.json`.
   - `files`: `build`, `src`, `ios`, `android` (without `build`/`.gradle`/`.cxx` outputs), `expo-module.config.json`,
     `README.md`, `LICENSE`, `CHANGELOG.md`.
   - `repository`, `homepage`, `bugs` → `https://github.com/VoidElle/expo-pinned-https`. `license: MIT`.
   - keywords: `expo`, `react-native`, `ssl-pinning`, `certificate-pinning`, `https`, `self-signed`, `iot`.
5. Remove the template `example/` for now (05 recreates it).
6. `npm install`, then `npm run build` and `npm run lint` must pass.

## Done when

- `npm run build`, `npm run lint` pass.
- `src/`, `ios/`, `android/` contain only the empty module skeleton.
