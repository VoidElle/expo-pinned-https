import axios from 'axios';
import { createPinnedClient, PinnedHostConfig } from 'expo-self-signed-https';
import { pinnedHttpsAdapter } from 'expo-self-signed-https/axios';
import { useEffect, useState } from 'react';
import { Button, Linking, Platform, ScrollView, StyleSheet, Text, TextInput, View } from 'react-native';

import { FIXTURES as f } from './fixtures';

// iOS simulator shares the Mac's network stack; the Android emulator reaches the host at 10.0.2.2.
const DEFAULT_HOST = Platform.OS === 'android' ? '10.0.2.2' : '127.0.0.1';

type Expect = { status: number } | { code: string; message?: RegExp };
type Case = { name: string; run: (host: string) => Promise<{ status: number }>; expect: Expect };

const url = (host: string, cert: string, path: string) => `https://${host}:${f[cert].port}${path}`;
const client = (host: string, config: PinnedHostConfig) => createPinnedClient({ hosts: { [host]: config } });
const get = (host: string, cert: string, config: PinnedHostConfig, path = '/json', timeoutMs?: number) =>
  client(host, config).request({ url: url(host, cert, path), timeoutMs });
const api = (host: string) =>
  axios.create({ adapter: pinnedHttpsAdapter(client(host, { certificates: [f.rsa2048.pem] })) });

const KEY_TYPES = ['rsa2048', 'rsa3072', 'rsa4096', 'ec256', 'ec384'];

const CASES: Case[] = [
  {
    name: 'right anchor, no pins',
    run: (h) => get(h, 'rsa2048', { certificates: [f.rsa2048.pem] }),
    expect: { status: 200 },
  },
  {
    name: 'right anchor, right pin',
    run: (h) => get(h, 'rsa2048', { certificates: [f.rsa2048.pem], pins: [f.rsa2048.pin] }),
    expect: { status: 200 },
  },
  {
    name: 'right anchor, wrong pin',
    run: (h) => get(h, 'rsa2048', { certificates: [f.rsa2048.pem], pins: [f.unrelated.pin] }),
    expect: { code: 'ERR_SELF_SIGNED_HTTPS_UNTRUSTED', message: /pin mismatch/ },
  },
  {
    name: 'unrelated anchor',
    run: (h) => get(h, 'rsa2048', { certificates: [f.unrelated.pem] }),
    expect: { code: 'ERR_SELF_SIGNED_HTTPS_UNTRUSTED' },
  },
  {
    name: 'CA anchor + CA pin, CA-signed leaf',
    run: (h) => get(h, 'ca-leaf', { certificates: [f.ca.pem], pins: [f.ca.pin] }),
    expect: { status: 200 },
  },
  ...KEY_TYPES.map<Case>((k) => ({
    name: `${k} with its pin`,
    run: (h) => get(h, k, { certificates: [f[k].pem], pins: [f[k].pin] }),
    expect: { status: 200 },
  })),
  {
    name: 'host not configured',
    run: (h) => client(h, { certificates: [f.rsa2048.pem] }).request({ url: 'https://203.0.113.1:8443/json' }),
    expect: { code: 'ERR_SELF_SIGNED_HTTPS_BAD_URL' },
  },
  {
    name: 'http:// URL',
    run: (h) => client(h, { certificates: [f.rsa2048.pem] }).request({ url: `http://${h}:8443/json` }),
    expect: { code: 'ERR_SELF_SIGNED_HTTPS_BAD_URL' },
  },
  {
    name: '/redirect not followed',
    run: (h) => get(h, 'rsa2048', { certificates: [f.rsa2048.pem] }, '/redirect'),
    expect: { status: 302 },
  },
  {
    name: '/slow with timeoutMs 2000',
    run: (h) => get(h, 'rsa2048', { certificates: [f.rsa2048.pem] }, '/slow', 2000),
    expect: { code: 'ERR_SELF_SIGNED_HTTPS_TIMEOUT' },
  },
  {
    name: 'axios /status/404',
    run: (h) => api(h).get(url(h, 'rsa2048', '/status/404')),
    expect: { code: 'ERR_BAD_REQUEST' },
  },
  {
    name: 'axios /status/500',
    run: (h) => api(h).get(url(h, 'rsa2048', '/status/500')),
    expect: { code: 'ERR_BAD_RESPONSE' },
  },
  {
    name: 'axios POST /echo JSON',
    run: async (h) => {
      const res = await api(h).post(url(h, 'rsa2048', '/echo'), JSON.stringify({ hello: 'world' }), {
        headers: { 'content-type': 'application/json' },
      });
      if (res.data?.hello !== 'world') {
        throw Object.assign(new Error(`echo mismatch: ${JSON.stringify(res.data)}`), { code: 'ECHO_MISMATCH' });
      }
      return res;
    },
    expect: { status: 200 },
  },
];

/** Runs one case; the result line is logged so it can be read from simulator / emulator logs. */
async function runCase(c: Case, host: string): Promise<string> {
  let line: string;
  try {
    const res = await c.run(host);
    const ok = 'status' in c.expect && res.status === c.expect.status;
    line = `${ok ? 'PASS' : 'FAIL'} ${c.name}: status ${res.status}`;
  } catch (e) {
    const { code, message = '' } = e as { code?: string; message?: string };
    const ok = 'code' in c.expect && code === c.expect.code && (!c.expect.message || c.expect.message.test(message));
    line = `${ok ? 'PASS' : 'FAIL'} ${c.name}: ${code} ${message}`;
  }
  console.log(`[e2e] ${line}`);
  return line;
}

export default function App() {
  const [host, setHost] = useState(DEFAULT_HOST);
  const [log, setLog] = useState<string[]>([]);

  const run = async (cases: Case[], h: string) => {
    for (const c of cases) {
      const line = await runCase(c, h);
      setLog((l) => [line, ...l]);
    }
    if (cases.length > 1) console.log('[e2e] DONE');
  };

  // `selfsignedhttps-example://autorun?host=...` runs every case, at launch or while the app is open, for log-driven e2e.
  useEffect(() => {
    const onUrl = (u?: string | null) => {
      if (!u?.includes('autorun')) return;
      const h = u.match(/host=([^&]+)/)?.[1] ?? DEFAULT_HOST;
      setHost(h);
      run(CASES, h);
    };
    Linking.getInitialURL().then(onUrl);
    const sub = Linking.addEventListener('url', ({ url }) => onUrl(url));
    return () => sub.remove();
  }, []);

  return (
    <View style={styles.container}>
      <TextInput style={styles.input} value={host} onChangeText={setHost} autoCapitalize="none" placeholder="host" />
      <Button title="Run all" onPress={() => run(CASES, host)} />
      <ScrollView style={styles.pane}>
        {CASES.map((c) => (
          <Button key={c.name} title={c.name} onPress={() => run([c], host)} />
        ))}
      </ScrollView>
      <ScrollView style={styles.pane}>
        {log.map((line, i) => (
          <Text key={i} style={[styles.line, { color: line.startsWith('PASS') ? 'green' : 'red' }]}>
            {line}
          </Text>
        ))}
      </ScrollView>
    </View>
  );
}

const styles = StyleSheet.create({
  container: { flex: 1, paddingTop: 60, paddingHorizontal: 12, backgroundColor: '#fff' },
  input: { borderWidth: 1, borderColor: '#999', padding: 8, marginBottom: 8 },
  pane: { flex: 1, marginTop: 8 },
  line: { fontFamily: Platform.OS === 'ios' ? 'Menlo' : 'monospace', fontSize: 11 },
});
