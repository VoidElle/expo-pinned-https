import { createPinnedClient, PinnedClientConfig } from '..';

const mockConstruct = jest.fn();
const mockRequest = jest.fn();

jest.mock('expo', () => ({
  ...jest.requireActual('expo'),
  requireNativeModule: () => ({
    PinnedClient: class {
      constructor(config: unknown) {
        mockConstruct(config);
      }
      request = mockRequest;
    },
  }),
}));

const CERT = '-----BEGIN CERTIFICATE-----\nMIIBszCCAVmgAwIBAgIU\n-----END CERTIFICATE-----\n';
const PIN = 'A'.repeat(43) + '=';

describe('createPinnedClient', () => {
  beforeEach(() => jest.clearAllMocks());

  it.each<[string, unknown]>([
    ['empty hosts', { hosts: {} }],
    ['empty host key', { hosts: { '': { certificates: [CERT] } } }],
    ['host with scheme', { hosts: { 'https://a.local': { certificates: [CERT] } } }],
    ['host with port', { hosts: { '10.0.0.1:443': { certificates: [CERT] } } }],
    ['host with whitespace', { hosts: { 'a b': { certificates: [CERT] } } }],
    ['no certificates', { hosts: { 'a.local': { certificates: [] } } }],
    ['non-PEM certificate', { hosts: { 'a.local': { certificates: ['MIIBszCC'] } } }],
    ['short pin', { hosts: { 'a.local': { certificates: [CERT], pins: ['abc='] } } }],
    ['pin without =', { hosts: { 'a.local': { certificates: [CERT], pins: ['A'.repeat(44)] } } }],
  ])('throws TypeError on %s', (_, config) => {
    expect(() => createPinnedClient(config as PinnedClientConfig)).toThrow(TypeError);
    expect(mockConstruct).not.toHaveBeenCalled();
  });

  it('passes the normalised config and request defaults to native', async () => {
    mockRequest.mockResolvedValue({ status: 204, headers: {}, body: '' });
    const client = createPinnedClient({
      hosts: { '10.0.0.1': { certificates: [CERT], pins: [PIN] }, 'b.local': { certificates: [CERT] } },
    });
    expect(mockConstruct).toHaveBeenCalledWith({
      hosts: [
        { host: '10.0.0.1', certificates: [CERT], pins: [PIN] },
        { host: 'b.local', certificates: [CERT], pins: [] },
      ],
      debug: false,
    });

    await client.request({ url: 'https://10.0.0.1/x' });
    expect(mockRequest).toHaveBeenCalledWith({
      url: 'https://10.0.0.1/x',
      method: 'GET',
      headers: {},
      body: null,
      timeoutMs: 0,
    });
  });
});
