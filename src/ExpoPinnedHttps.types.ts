export type PinnedHostConfig = {
  /** PEM certificates (`-----BEGIN CERTIFICATE-----`). The only trust anchors for this host. */
  certificates: string[];
  /** Optional base64 SHA-256 SPKI pins; at least one certificate of the validated chain must match one. */
  pins?: string[];
};

export type PinnedClientConfig = {
  /** Allowed hosts (host only, no scheme or port) and their trust configuration. */
  hosts: Record<string, PinnedHostConfig>;
  /** Verbose native logs. */
  debug?: boolean;
};

export type PinnedRequest = {
  url: string;
  method?: string;
  headers?: Record<string, string>;
  body?: string | null;
  /** 0 or unset = platform default (60 s). */
  timeoutMs?: number;
};

export type PinnedResponse = {
  status: number;
  /** Lowercased header names. */
  headers: Record<string, string>;
  body: string;
};

export type PinnedClient = {
  /** Resolves for every HTTP status; rejects only on transport failure. */
  request(req: PinnedRequest): Promise<PinnedResponse>;
};

export type PinnedHttpsErrorCode =
  | 'ERR_PINNED_HTTPS_BAD_URL'
  | 'ERR_PINNED_HTTPS_UNTRUSTED'
  | 'ERR_PINNED_HTTPS_TIMEOUT'
  | 'ERR_PINNED_HTTPS_NETWORK';
