# Security model

This library replaces the system's trust decision for the hosts you configure. Read this page before shipping.

## Trust rules

The same rules apply on iOS and Android:

1. **Only the given certificates are trust anchors.** System CAs are never trusted by a pinned client, even for a
   host with a public certificate.
2. **The chain must validate to one of those anchors**: signatures, validity dates and basic constraints, checked
   by the platform validator (iOS `SecTrust` with the basic X.509 policy, Android PKIX).
3. **Pins, when given, must match.** At least one certificate of the validated chain (leaf, intermediate or the
   anchor) must have a SPKI SHA-256 equal to one of the host's pins.
4. **Only configured hosts are reachable.** The URL host must be one of the `hosts` keys (exact match,
   case-insensitive, any port). Other hosts reject with `ERR_SELF_SIGNED_HTTPS_BAD_URL` before any connection.
5. **`https` only, TLS 1.2 minimum.**
6. **Redirects are not followed.** A 3xx resolves as a response; following it is the caller's decision.
7. **No cookies, no cache.** The client keeps no state between requests. (Android exception: see
   [Limitations](limitations.md#android).)

## No hostname check, and why

A normal HTTPS client also checks that the certificate names the host (Subject Alternative Name). This client does
not.

- Devices on a local network usually have no stable name: they are reached by IP, often assigned by DHCP, and
  their certificate cannot list an address that is not known at manufacturing time.
- On iOS the only built-in hostname check is Apple's SSL policy, which also rejects typical device certificates
  (validity over 825 days, no `serverAuth` extended key usage).

What replaces it: trust is limited to the certificates you ship **for that host**, optionally narrowed by a pin,
and requests can only go to the hosts you list.

## What this protects against

- A different server on the same network, or anyone intercepting the traffic, without the private key of a
  trusted certificate: the connection is refused (`ERR_SELF_SIGNED_HTTPS_UNTRUSTED`).
- A certificate issued by any public or corporate CA, including CAs installed by the user or an MDM profile: not
  trusted.
- Requests leaking to other hosts through a redirect or a wrong URL: refused.

## What it does not protect against

- **A leaked private key.** Anyone with the private key of a trusted certificate is accepted, for every host that
  lists that certificate. If many devices share one certificate and key, extracting the key from one device
  compromises all of them: prefer per-device keys, or a CA with per-device certificates plus pins.
- **Listing a certificate for the wrong host.** Without a hostname check, the host ⇄ certificate mapping in your
  config is the only binding. Keep it exact.
- **A compromised app.** Whoever controls your JS (including through OTA updates) controls the trusted
  certificates.
- **Trust on first use done wrong.** Fetching a device's certificate over the same untrusted network and trusting
  it gives no protection on that first connection: see
  [Per-device certificates](certificates.md#per-device-certificates).

## Logging

Native logs never include request or response bodies, or header values. They include URLs, statuses, timings and
trust decisions. See [Debugging](debugging.md).

## Reporting a vulnerability

See [SECURITY.md](SECURITY.md).
