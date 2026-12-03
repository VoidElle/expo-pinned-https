package expo.modules.selfsignedhttps

import java.io.IOException
import java.net.SocketTimeoutException
import java.security.KeyStore
import java.security.MessageDigest
import java.security.cert.CertificateException
import java.security.cert.CertificateFactory
import java.security.cert.X509Certificate
import javax.net.ssl.SSLHandshakeException
import javax.net.ssl.SSLPeerUnverifiedException
import javax.net.ssl.TrustManagerFactory
import javax.net.ssl.X509TrustManager

// Pure JVM helpers (no Android / Expo imports) so they can be compiled and checked off-device.

const val ERR_BAD_CONFIG = "ERR_SELF_SIGNED_HTTPS_BAD_CONFIG"
const val ERR_BAD_URL = "ERR_SELF_SIGNED_HTTPS_BAD_URL"
const val ERR_UNTRUSTED = "ERR_SELF_SIGNED_HTTPS_UNTRUSTED"
const val ERR_TIMEOUT = "ERR_SELF_SIGNED_HTTPS_TIMEOUT"
const val ERR_NETWORK = "ERR_SELF_SIGNED_HTTPS_NETWORK"

/** Parses one PEM certificate; throws CertificateException if it is not exactly one X.509 certificate. */
fun parsePemCertificate(pem: String): X509Certificate {
  // CertificateFactory reads PEM (BEGIN/END CERTIFICATE + base64) directly.
  val certs = CertificateFactory.getInstance("X.509").generateCertificates(pem.trim().byteInputStream())
  if (certs.size != 1) throw CertificateException("expected 1 certificate, got ${certs.size}")
  return certs.first() as X509Certificate
}

/** Platform PKIX trust manager whose only anchors are [anchors] (system CAs are not included). */
fun anchorOnlyTrustManager(anchors: List<X509Certificate>): X509TrustManager {
  val keyStore = KeyStore.getInstance(KeyStore.getDefaultType()).apply { load(null, null) }
  anchors.forEachIndexed { i, cert -> keyStore.setCertificateEntry("anchor$i", cert) }
  val tmf = TrustManagerFactory.getInstance(TrustManagerFactory.getDefaultAlgorithm()).apply { init(keyStore) }
  return tmf.trustManagers.filterIsInstance<X509TrustManager>().first()
}

/** SHA-256 of the DER SubjectPublicKeyInfo (`publicKey.encoded` is already SPKI DER). Base64 is done by the caller. */
fun spkiSha256(cert: X509Certificate): ByteArray =
  MessageDigest.getInstance("SHA-256").digest(cert.publicKey.encoded)

/**
 * Certificates of the validated chain: what the server sent plus the configured anchor that signed its top
 * certificate (servers usually do not send the root). Matches iOS, which pins over the evaluated chain.
 */
fun validatedChain(served: List<X509Certificate>, anchors: List<X509Certificate>): List<X509Certificate> {
  val top = served.lastOrNull() ?: return emptyList()
  val issuers = anchors.filter { anchor ->
    anchor != top && anchor.subjectX500Principal == top.issuerX500Principal &&
      runCatching { top.verify(anchor.publicKey) }.isSuccess
  }
  return served + issuers
}

/** Maps a transport exception to (code, message). */
fun classifyError(e: Throwable): Pair<String, String> {
  val chain = generateSequence(e) { it.cause }.toList()
  val root = chain.last()
  val reason = if (root === e) "${e.message}" else "${e.message} (cause: ${root.message})"
  return when {
    chain.any { it is SocketTimeoutException } -> ERR_TIMEOUT to "Request timed out: $reason"
    chain.any { it is SSLHandshakeException || it is SSLPeerUnverifiedException || it is CertificateException } ->
      ERR_UNTRUSTED to "Untrusted server: $reason"
    else -> ERR_NETWORK to "Network error: ${if (e is IOException) "" else "${e.javaClass.simpleName}: "}$reason"
  }
}
