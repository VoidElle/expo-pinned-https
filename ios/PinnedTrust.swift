import CryptoKit
import Foundation
import Security

// Pure trust helpers: no ExpoModulesCore import, so this file typechecks and runs standalone.

/// Decodes one PEM certificate (header/footer and whitespace stripped). nil when not a valid X.509 certificate.
func pinnedCertificate(fromPEM pem: String) -> SecCertificate? {
  let base64 = pem
    .replacingOccurrences(of: "-----BEGIN CERTIFICATE-----", with: "")
    .replacingOccurrences(of: "-----END CERTIFICATE-----", with: "")
    .components(separatedBy: .whitespacesAndNewlines)
    .joined()
  guard let der = Data(base64Encoded: base64) else { return nil }
  return SecCertificateCreateWithData(nil, der as CFData)
}

/// DER header of the SubjectPublicKeyInfo per key type and size: iOS exports only the raw key
/// (PKCS#1 RSAPublicKey, or 04||X||Y for EC), so the header is prepended before hashing.
///
/// Checked with OpenSSL 3.6.4, one self-signed cert per key type:
///   openssl req -x509 -newkey rsa:2048 -nodes -keyout k -out c.pem -days 1 -subj /CN=t   (also rsa:3072, rsa:4096,
///   and -newkey ec -pkeyopt ec_paramgen_curve:P-256 / P-384 / P-521)
///   openssl x509 -in c.pem -pubkey -noout | openssl pkey -pubin -outform der > spki.der
///   header = first (total - raw) bytes of spki.der, raw = `openssl rsa -RSAPublicKey_out -outform der` size for RSA
///   (270 / 398 / 526) and 65 / 97 / 133 for EC. All six headers below match byte for byte, and
///   SHA-256(header + SecKeyCopyExternalRepresentation) equals
///   `openssl x509 -pubkey -noout | openssl pkey -pubin -outform der | openssl dgst -sha256 -binary | base64`.
func pinnedSpkiHeader(keyType: String, bits: Int) -> Data? {
  let rsa = kSecAttrKeyTypeRSA as String
  let ec = kSecAttrKeyTypeECSECPrimeRandom as String
  switch (keyType, bits) {
  case (rsa, 2048):
    return Data([
      0x30, 0x82, 0x01, 0x22, 0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01,
      0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x0F, 0x00,
    ])
  case (rsa, 3072):
    return Data([
      0x30, 0x82, 0x01, 0xA2, 0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01,
      0x01, 0x05, 0x00, 0x03, 0x82, 0x01, 0x8F, 0x00,
    ])
  case (rsa, 4096):
    return Data([
      0x30, 0x82, 0x02, 0x22, 0x30, 0x0D, 0x06, 0x09, 0x2A, 0x86, 0x48, 0x86, 0xF7, 0x0D, 0x01, 0x01,
      0x01, 0x05, 0x00, 0x03, 0x82, 0x02, 0x0F, 0x00,
    ])
  case (ec, 256):
    return Data([
      0x30, 0x59, 0x30, 0x13, 0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01, 0x06, 0x08, 0x2A,
      0x86, 0x48, 0xCE, 0x3D, 0x03, 0x01, 0x07, 0x03, 0x42, 0x00,
    ])
  case (ec, 384):
    return Data([
      0x30, 0x76, 0x30, 0x10, 0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01, 0x06, 0x05, 0x2B,
      0x81, 0x04, 0x00, 0x22, 0x03, 0x62, 0x00,
    ])
  case (ec, 521):
    return Data([
      0x30, 0x81, 0x9B, 0x30, 0x10, 0x06, 0x07, 0x2A, 0x86, 0x48, 0xCE, 0x3D, 0x02, 0x01, 0x06, 0x05,
      0x2B, 0x81, 0x04, 0x00, 0x23, 0x03, 0x81, 0x86, 0x00,
    ])
  default:
    return nil
  }
}

/// Base64 SHA-256 of the certificate's SPKI, or nil for a key type/size missing from the header table.
func pinnedSpkiSha256(_ certificate: SecCertificate) -> String? {
  guard let key = SecCertificateCopyKey(certificate),
        let raw = SecKeyCopyExternalRepresentation(key, nil) as Data?,
        let attributes = SecKeyCopyAttributes(key) as? [CFString: Any],
        let keyType = attributes[kSecAttrKeyType] as? String,
        let bits = attributes[kSecAttrKeySizeInBits] as? Int,
        let header = pinnedSpkiHeader(keyType: keyType, bits: bits)
  else { return nil }
  return Data(SHA256.hash(data: header + raw)).base64EncodedString()
}

/// Evaluates the server trust against the host's anchors only, then the optional pins. nil when trusted, else the reason.
func pinnedTrustFailure(_ trust: SecTrust, anchors: [SecCertificate], pins: Set<String>) -> String? {
  // Basic X.509 policy, not SSL: Apple's SSL policy rejects typical IoT certificates (validity > 825 days,
  // no serverAuth EKU) and checks the hostname. Anchors-only + host allowlist + optional pin replace it.
  guard SecTrustSetPolicies(trust, SecPolicyCreateBasicX509()) == errSecSuccess,
        SecTrustSetAnchorCertificates(trust, anchors as CFArray) == errSecSuccess,
        SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess
  else { return "could not configure SecTrust" }
  var evalError: CFError?
  guard SecTrustEvaluateWithError(trust, &evalError) else {
    return "chain not anchored to the configured certificates: \((evalError as Error?)?.localizedDescription ?? "unknown")"
  }
  if pins.isEmpty { return nil }
  // Every cert of the validated chain may match; unknown key types are skipped, not an error by themselves.
  let chain = (SecTrustCopyCertificateChain(trust) as? [SecCertificate]) ?? []
  let got = chain.compactMap(pinnedSpkiSha256)
  if got.contains(where: pins.contains) { return nil }
  return "SPKI pin mismatch: got \(got.isEmpty ? "no supported key" : got.joined(separator: ", ")), expected one of \(pins.sorted().joined(separator: ", "))"
}
