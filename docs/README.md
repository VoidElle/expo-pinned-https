# expo-self-signed-https documentation

## Using the library

- [Getting started](getting-started.md): requirements, install, first request, axios.
- [API reference](api.md): `createPinnedClient`, `request`, `pinnedHttpsAdapter`, types.
- [Error handling](error-handling.md): error codes, reading the reason, axios errors.
- [Certificates and pins](certificates.md): getting a certificate and its pin, shipping them in the app,
  per-device certificates, rotation.
- [Debugging](debugging.md): native logs and the common failures.
- [Limitations](limitations.md): what is not supported, per platform.

## Security

- [Security model](security-model.md): trust rules, why there is no hostname check, what an attacker can and cannot do.
- [Reporting a vulnerability](SECURITY.md)

## Working on the library

- [Contributing](CONTRIBUTING.md): setup, checks, code layout, the JS ⇄ native contract.
- [Testing](testing.md): unit tests and the end-to-end suite.
- [Releases](https://github.com/VoidElle/expo-self-signed-https/releases)
