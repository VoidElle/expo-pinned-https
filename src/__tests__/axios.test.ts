import { AxiosError, create } from 'axios';

import type { PinnedClient } from '..';
import { pinnedHttpsAdapter } from '../axios';

const request = jest.fn<ReturnType<PinnedClient['request']>, Parameters<PinnedClient['request']>>();
const api = create({
  baseURL: 'https://10.0.0.1:8443',
  timeout: 5000,
  adapter: pinnedHttpsAdapter({ request }),
});

const nativeError = (code: string) => Object.assign(new Error(code), { code });

describe('pinnedHttpsAdapter', () => {
  beforeEach(() => request.mockReset());

  it('returns a 200 JSON body parsed by axios', async () => {
    request.mockResolvedValue({ status: 200, headers: { 'content-type': 'application/json' }, body: '{"a":1}' });
    const res = await api.post('/x', JSON.stringify({ b: 2 }), {
      headers: { 'Content-Type': 'application/json' },
    });
    expect(res.data).toEqual({ a: 1 });
    expect(request).toHaveBeenCalledWith(
      expect.objectContaining({
        url: 'https://10.0.0.1:8443/x',
        method: 'POST',
        body: '{"b":2}',
        timeoutMs: 5000,
      })
    );
  });

  it.each([
    [404, AxiosError.ERR_BAD_REQUEST],
    [500, AxiosError.ERR_BAD_RESPONSE],
  ])('rejects %i with %s and keeps the response', async (status, code) => {
    request.mockResolvedValue({ status, headers: {}, body: 'nope' });
    const error = await api.get('/x').catch((e) => e);
    expect(error).toBeInstanceOf(AxiosError);
    expect(error.code).toBe(code);
    expect(error.response.status).toBe(status);
    expect(error.response.data).toBe('nope');
  });

  it('maps a native timeout to ECONNABORTED', async () => {
    request.mockRejectedValue(nativeError('ERR_SELF_SIGNED_HTTPS_TIMEOUT'));
    const error = await api.get('/x').catch((e) => e);
    expect(error.code).toBe(AxiosError.ECONNABORTED);
    expect(error.message).toBe('timeout of 5000ms exceeded');
  });

  it('maps a trust failure to ERR_NETWORK with the cause', async () => {
    const cause = nativeError('ERR_SELF_SIGNED_HTTPS_UNTRUSTED');
    request.mockRejectedValue(cause);
    const error = await api.get('/x').catch((e) => e);
    expect(error.code).toBe(AxiosError.ERR_NETWORK);
    expect(error.message).toBe('Network Error');
    expect(error.cause).toBe(cause);
  });

  it('rejects a FormData body with ERR_NOT_SUPPORT', async () => {
    const error = await api.post('/x', new FormData()).catch((e) => e);
    expect(error.code).toBe(AxiosError.ERR_NOT_SUPPORT);
    expect(request).not.toHaveBeenCalled();
  });

  it('clears Content-Type on a GET without body', async () => {
    request.mockResolvedValue({ status: 200, headers: {}, body: '' });
    await api.get('/x', { headers: { 'Content-Type': 'application/json', Accept: 'text/plain' } });
    const { headers } = request.mock.calls[0][0];
    expect(Object.keys(headers!).map((k) => k.toLowerCase())).not.toContain('content-type');
    expect(headers).toMatchObject({ Accept: 'text/plain' });
  });
});
