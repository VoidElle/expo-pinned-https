# Certificates and pins

## Getting the server certificate

Print the chain the server sends:

```sh
openssl s_client -connect 192.168.1.10:443 -showcerts </dev/null
```

Each `-----BEGIN CERTIFICATE-----` … `-----END CERTIFICATE-----` block is one certificate; the first is the
server's own (leaf). Save the one you want to trust to `cert.pem`.

Which one to trust:

- **Self-signed server** (one certificate): trust that certificate.
- **Server signed by your own CA**: trust the CA certificate. Every server certificate that CA signs is then
  accepted for the hosts that list it. The CA is usually not sent by the server: take it from where it was created.

> [!CAUTION]
> A certificate downloaded with `openssl s_client` is only as trustworthy as the network you downloaded it over.
> Compare its fingerprint (`openssl x509 -in cert.pem -noout -fingerprint -sha256`) with one from a trusted source
> (the device's documentation, its label, its admin page over a cable) before you ship it.

## Computing a pin

A pin is the base64 SHA-256 of the certificate's SubjectPublicKeyInfo:

```sh
openssl x509 -in cert.pem -pubkey -noout | openssl pkey -pubin -outform der \
  | openssl dgst -sha256 -binary | openssl enc -base64
```

The pin depends only on the public key. A certificate renewed with the same key keeps its pin; one issued with a
new key does not.

Supported key types: RSA 2048, 3072 and 4096, EC P-256 and P-384. P-521 works for a CA but not for the server key:
see [Limitations](limitations.md).

## Do you need pins?

`certificates` alone already limits trust to what you ship. Pins add a second condition:

| Setup | Accepted |
|-------|----------|
| Self-signed cert, no pin | That certificate only. A pin adds little. |
| Your CA, no pin | Any certificate your CA signed. |
| Your CA + pin of one server key | Only chains containing that key. |
| Several CAs + pin of one CA key | Only chains through that CA. With a single CA it adds nothing. |

## Shipping certificates in the app

Certificates are public data: putting them in the JS bundle is fine.

```ts
// certs.ts
export const DEVICE_CA = `-----BEGIN CERTIFICATE-----
MIIB...
-----END CERTIFICATE-----`;
```

Whoever can change your JS (for example through an OTA update) can change the trusted certificates. That is the
same party that already controls the app, so it is not a new risk; but treat the certificates file like code:
reviewed, versioned, never loaded from the network at runtime.

## Per-device certificates

If every device has its own self-signed certificate, the app cannot ship them all. It needs each device's
certificate (or pin) from a channel that an attacker on the local network cannot tamper with, for example:

- a QR code or label on the device, scanned during setup;
- your backend, over normal HTTPS with system trust, keyed by the device serial number;
- a factory database delivered with the app.

Store it with the device record (secure storage if you consider it sensitive), then build the client from it:

```ts
const client = createPinnedClient({
  hosts: { [device.ip]: { certificates: [device.certificatePem] } },
});
```

The library has no API to read a server's certificate and trust it on first use. Doing so would trust whoever
answers first on that network: if you choose that model anyway, make it an explicit, user-visible pairing step.

## Rotation

To replace a certificate without breaking installed apps:

1. Release an app version whose host lists **both** the old and the new certificate (and both pins, if you use
   pins).
2. Switch the server or devices to the new certificate.
3. When no supported app version still needs the old one, remove it in a later release.

Validity dates are checked by the platform's certificate validator. Track the expiry of the certificates you ship
(`openssl x509 -in cert.pem -noout -enddate`); the behaviour with an expired certificate is not covered by the test
suite.
