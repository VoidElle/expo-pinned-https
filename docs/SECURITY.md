# Security policy

## Reporting a vulnerability

Do not open a public issue for a security problem.

Report it privately through GitHub: **Security** tab of the repository → **Report a vulnerability**
([direct link](https://github.com/VoidElle/expo-self-signed-https/security/advisories/new)).

Include:

- the version of `expo-self-signed-https`, the platform (iOS / Android) and its version;
- what an attacker can do, and under which conditions (same network, control of a server, …);
- steps or a minimal config to reproduce.

You will get an answer within 7 days. Please wait for a fix to be released before disclosing details.

## In scope

Anything that makes a pinned client accept a server it should refuse, or send a request it should not:
trust-rule bypasses, pin checks that can be skipped, requests to hosts outside `hosts`, redirects being followed,
secrets in native logs.

Behaviour documented in the [Security model](security-model.md) (for example, no hostname check) is not a vulnerability.

## Supported versions

| Version | Supported |
|---------|-----------|
| 0.1.x | yes |
