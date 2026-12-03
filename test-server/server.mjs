// e2e HTTPS test server, no dependencies.
//   node test-server/server.mjs              all certs, one port each (SERVERS)
//   node test-server/server.mjs ec256 8443   one cert on one port
// Certs come from scripts/make-test-certs.sh.
import { readFileSync } from 'node:fs';
import { createServer } from 'node:https';
import { fileURLToPath } from 'node:url';

/** Served cert name -> port. The example app's fixtures use the same table. */
export const SERVERS = {
  rsa2048: 8443,
  rsa3072: 8444,
  rsa4096: 8445,
  ec256: 8446,
  ec384: 8447,
  ec521: 8448,
  'ca-leaf': 8449,
};

const certDir = new URL('./certs/', import.meta.url);

function handle(req, res) {
  const send = (status, body, headers = {}) => {
    res.writeHead(status, { 'content-type': 'application/json', ...headers });
    res.end(typeof body === 'string' ? body : JSON.stringify(body));
  };
  const url = new URL(req.url, 'https://localhost');
  const status = url.pathname.match(/^\/status\/(\d{3})$/);
  if (req.method === 'GET' && url.pathname === '/json') return send(200, { ok: true });
  if (req.method === 'GET' && status) return send(Number(status[1]), { status: Number(status[1]) });
  if (req.method === 'GET' && url.pathname === '/redirect') return send(302, '', { location: '/json' });
  if (req.method === 'GET' && url.pathname === '/slow') return setTimeout(() => send(200, { slow: true }), 10_000);
  if (req.method === 'POST' && url.pathname === '/echo') {
    const chunks = [];
    req.on('data', (c) => chunks.push(c));
    req.on('end', () =>
      send(200, Buffer.concat(chunks).toString('utf8'), { 'content-type': req.headers['content-type'] ?? 'text/plain' })
    );
    return;
  }
  send(404, { error: 'not found' });
}

function start(name, port) {
  const server = createServer(
    {
      cert: readFileSync(new URL(`${name}.cert.pem`, certDir)),
      key: readFileSync(new URL(`${name}.key.pem`, certDir)),
    },
    (req, res) => {
      console.log(`[${name}:${port}] ${req.method} ${req.url}`);
      handle(req, res);
    }
  );
  server.listen(port, '0.0.0.0', () => console.log(`${name} on https://0.0.0.0:${port}`));
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [name, port] = process.argv.slice(2);
  if (name) start(name, Number(port ?? 8443));
  else Object.entries(SERVERS).forEach(([n, p]) => start(n, p));
}
