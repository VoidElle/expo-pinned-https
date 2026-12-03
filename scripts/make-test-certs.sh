#!/usr/bin/env bash
# Generates the e2e test certificates into test-server/certs/ (gitignored) and prints each SPKI pin.
# Needs OpenSSL 3 (LibreSSL lacks -addext / -copy_extensions). Re-running replaces every file.
set -euo pipefail

OUT="$(cd "$(dirname "$0")/.." && pwd)/test-server/certs"
DAYS=7300 # 20 years: the IoT case (Apple's SSL policy would reject > 825 days)
mkdir -p "$OUT"
cd "$OUT"
rm -f ./*.pem

if ! openssl version | grep -q '^OpenSSL 3'; then
  echo "OpenSSL 3 required, got: $(openssl version)" >&2
  exit 1
fi

# self_signed <name> <-newkey arg...>: self-signed leaf, no EKU (no serverAuth) unless extra -addext given
self_signed() {
  local name="$1"
  shift
  openssl req -x509 -nodes -days "$DAYS" -subj "/CN=expo-pinned-https test $name" \
    -keyout "$name.key.pem" -out "$name.cert.pem" "$@" 2>/dev/null
}

self_signed rsa2048 -newkey rsa:2048 -addext "extendedKeyUsage=serverAuth" -addext "subjectAltName=IP:127.0.0.1,IP:10.0.2.2"
self_signed rsa3072 -newkey rsa:3072
self_signed rsa4096 -newkey rsa:4096
self_signed ec256 -newkey ec -pkeyopt ec_paramgen_curve:P-256
self_signed ec384 -newkey ec -pkeyopt ec_paramgen_curve:P-384
self_signed ec521 -newkey ec -pkeyopt ec_paramgen_curve:P-521
self_signed unrelated -newkey rsa:2048 # wrong-anchor case: never served

# CA-as-anchor case: small CA + EC leaf signed by it
self_signed ca -newkey rsa:2048 -addext "basicConstraints=critical,CA:TRUE" -addext "keyUsage=critical,keyCertSign,cRLSign"
openssl req -new -nodes -newkey ec -pkeyopt ec_paramgen_curve:P-256 -subj "/CN=expo-pinned-https test ca-leaf" \
  -keyout ca-leaf.key.pem -out ca-leaf.csr.pem 2>/dev/null
openssl x509 -req -in ca-leaf.csr.pem -CA ca.cert.pem -CAkey ca.key.pem -CAcreateserial -days "$DAYS" \
  -extfile <(printf 'basicConstraints=critical,CA:FALSE\nkeyUsage=critical,digitalSignature,keyEncipherment\n') \
  -out ca-leaf.cert.pem 2>/dev/null
rm -f ca-leaf.csr.pem ca.cert.srl

for cert in *.cert.pem; do
  pin=$(openssl x509 -in "$cert" -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64)
  printf '%-10s %s\n' "${cert%.cert.pem}" "$pin"
done
