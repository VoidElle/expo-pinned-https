# e2e test server

```sh
scripts/make-test-certs.sh        # writes test-server/certs/ (gitignored) and prints the SPKI pins
node scripts/make-fixtures.mjs    # embeds the certs and pins in example/fixtures.ts (gitignored)
node test-server/server.mjs       # every cert on its own port (see SERVERS in server.mjs)
```

Routes: `GET /json` 200, `GET /status/:code`, `GET /redirect` 302 to `/json`, `GET /slow` answers after 10 s,
`POST /echo` echoes the body and `content-type`.

The certificates and keys are test-only and must never be committed.
