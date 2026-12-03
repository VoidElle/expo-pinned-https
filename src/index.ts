import type { PinnedClient, PinnedClientConfig } from './ExpoSelfSignedHttps.types';
import ExpoSelfSignedHttpsModule from './ExpoSelfSignedHttpsModule';

export * from './ExpoSelfSignedHttps.types';

const PEM = /^-----BEGIN CERTIFICATE-----\s+[A-Za-z0-9+/=\s]+-----END CERTIFICATE-----$/;
const PIN = /^[A-Za-z0-9+/]{43}=$/;
const BAD_HOST = /[/:\s]/;

/** Creates an HTTPS client that trusts only the given certificates. Throws `TypeError` on bad config. */
export function createPinnedClient(config: PinnedClientConfig): PinnedClient {
  const entries = Object.entries(config?.hosts ?? {});
  if (entries.length === 0) throw new TypeError('expo-self-signed-https: `hosts` must not be empty');

  const hosts = entries.map(([host, hostConfig]) => {
    if (!host || BAD_HOST.test(host)) {
      throw new TypeError(
        `expo-self-signed-https: invalid host "${host}" (host only: no scheme, port, path or whitespace)`
      );
    }
    const certificates = hostConfig?.certificates ?? [];
    if (certificates.length === 0) {
      throw new TypeError(`expo-self-signed-https: host "${host}" needs at least one certificate`);
    }
    certificates.forEach((cert, i) => {
      if (typeof cert !== 'string' || !PEM.test(cert.trim())) {
        throw new TypeError(`expo-self-signed-https: host "${host}" certificate #${i} is not a PEM certificate`);
      }
    });
    const pins = hostConfig.pins ?? [];
    pins.forEach((pin) => {
      if (typeof pin !== 'string' || !PIN.test(pin)) {
        throw new TypeError(
          `expo-self-signed-https: host "${host}" pin "${pin}" is not a base64 SHA-256 (44 chars ending in "=")`
        );
      }
    });
    return { host, certificates, pins };
  });

  const native = new ExpoSelfSignedHttpsModule.PinnedClient({ hosts, debug: config.debug ?? false });

  return {
    request: (req) =>
      native.request({
        url: req.url,
        method: req.method ?? 'GET',
        headers: req.headers ?? {},
        body: req.body ?? null,
        timeoutMs: req.timeoutMs ?? 0,
      }),
  };
}
