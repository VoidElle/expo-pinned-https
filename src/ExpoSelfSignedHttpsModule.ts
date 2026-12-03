import { NativeModule, requireNativeModule, SharedObject } from 'expo';

import type { PinnedResponse } from './ExpoSelfSignedHttps.types';

// JS⇄native contract shared with ios/ and android/: keep in sync.
export type NativePinnedClientConfig = {
  hosts: { host: string; certificates: string[]; pins: string[] }[];
  debug: boolean;
};

export type NativePinnedRequest = {
  url: string;
  method: string;
  headers: Record<string, string>;
  body: string | null;
  timeoutMs: number;
};

export declare class NativePinnedClient extends SharedObject {
  constructor(config: NativePinnedClientConfig);
  request(req: NativePinnedRequest): Promise<PinnedResponse>;
}

declare class ExpoSelfSignedHttpsModule extends NativeModule {
  PinnedClient: typeof NativePinnedClient;
}

export default requireNativeModule<ExpoSelfSignedHttpsModule>('ExpoSelfSignedHttps');
