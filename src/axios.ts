import axios, { AxiosAdapter, AxiosError, AxiosHeaders, AxiosResponse } from 'axios';

import type { PinnedClient, PinnedResponse } from './ExpoSelfSignedHttps.types';

/** axios adapter sending requests through a pinned client. Responses follow axios `settle` semantics. */
export function pinnedHttpsAdapter(client: PinnedClient): AxiosAdapter {
  return async (config) => {
    // shortcut: string bodies and text/json responses only (v1 non-goal: binary, FormData, streaming)
    if (config.data != null && typeof config.data !== 'string') {
      throw new AxiosError(
        'pinnedHttpsAdapter supports only string request bodies',
        AxiosError.ERR_NOT_SUPPORT,
        config
      );
    }
    if (config.responseType && config.responseType !== 'json' && config.responseType !== 'text') {
      throw new AxiosError(
        `pinnedHttpsAdapter does not support responseType "${config.responseType}"`,
        AxiosError.ERR_NOT_SUPPORT,
        config
      );
    }
    if (config.data == null) config.headers.setContentType(null); // same as axios xhr adapter

    let res: PinnedResponse;
    try {
      res = await client.request({
        url: axios.getUri(config),
        method: (config.method ?? 'get').toUpperCase(),
        headers: config.headers.toJSON(true) as Record<string, string>,
        body: config.data ?? null,
        timeoutMs: config.timeout ?? 0,
      });
    } catch (error) {
      // Same codes the default adapters give: a trust failure is a plain network error
      const timedOut = (error as { code?: string })?.code === 'ERR_SELF_SIGNED_HTTPS_TIMEOUT';
      throw Object.assign(
        new AxiosError(
          timedOut ? `timeout of ${config.timeout}ms exceeded` : 'Network Error',
          timedOut ? AxiosError.ECONNABORTED : AxiosError.ERR_NETWORK,
          config
        ),
        { cause: error }
      );
    }

    const response: AxiosResponse = {
      data: res.body, // parsed per responseType by axios transformResponse
      status: res.status,
      statusText: '',
      headers: new AxiosHeaders(res.headers),
      config,
      request: undefined,
    };
    if (!config.validateStatus || config.validateStatus(res.status)) return response;
    throw new AxiosError(
      `Request failed with status code ${res.status}`,
      res.status >= 500 ? AxiosError.ERR_BAD_RESPONSE : AxiosError.ERR_BAD_REQUEST,
      config,
      undefined,
      response
    );
  };
}
