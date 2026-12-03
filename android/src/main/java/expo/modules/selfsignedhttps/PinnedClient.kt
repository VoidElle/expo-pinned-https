package expo.modules.selfsignedhttps

import android.os.SystemClock
import android.util.Base64
import android.util.Log
import expo.modules.kotlin.AppContext
import expo.modules.kotlin.exception.CodedException
import expo.modules.kotlin.sharedobjects.SharedObject
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.withContext
import java.net.InetAddress
import java.net.Socket
import java.net.URL
import java.security.cert.X509Certificate
import javax.net.ssl.HostnameVerifier
import javax.net.ssl.HttpsURLConnection
import javax.net.ssl.SSLContext
import javax.net.ssl.SSLSocket
import javax.net.ssl.SSLSocketFactory

private const val TAG = "ExpoSelfSignedHttps"
private const val DEFAULT_TIMEOUT_MS = 60_000

private class PinnedHost(
  val anchors: List<X509Certificate>,
  val pins: Set<String>,
  val socketFactory: SSLSocketFactory
)

class PinnedClient(appContext: AppContext, config: PinnedClientConfig) : SharedObject(appContext) {
  private val debug = config.debug
  private val hosts: Map<String, PinnedHost> = config.hosts.associate { host ->
    val anchors = host.certificates.mapIndexed { i, pem ->
      try {
        parsePemCertificate(pem)
      } catch (e: Exception) {
        throw CodedException(ERR_BAD_CONFIG, "Invalid certificate #$i for host ${host.host}: ${e.message}", e)
      }
    }
    val context = SSLContext.getInstance("TLS").apply { init(null, arrayOf(anchorOnlyTrustManager(anchors)), null) }
    host.host.lowercase() to PinnedHost(anchors, host.pins.toSet(), Tls12SocketFactory(context.socketFactory))
  }

  suspend fun request(request: PinnedRequest): Map<String, Any> = withContext(Dispatchers.IO) {
    try {
      perform(request)
    } catch (e: CodedException) {
      Log.e(TAG, "${request.method} ${request.url} failed: ${e.code} ${e.message}")
      throw e
    } catch (e: Exception) {
      val (code, message) = classifyError(e)
      Log.e(TAG, "${request.method} ${request.url} failed: $code $message")
      throw CodedException(code, message, e)
    }
  }

  private fun perform(request: PinnedRequest): Map<String, Any> {
    val url = runCatching { URL(request.url) }.getOrNull()
      ?: throw CodedException(ERR_BAD_URL, "Invalid URL: ${request.url}", null)
    if (url.protocol != "https") throw CodedException(ERR_BAD_URL, "Only https URLs are allowed: ${request.url}", null)
    val host = hosts[url.host.lowercase()] ?: throw CodedException(ERR_BAD_URL, "Host not configured: ${url.host}", null)
    val method = request.method.uppercase()
    if (method == "PATCH") throw CodedException(ERR_NETWORK, "PATCH is not supported on Android", null)

    val started = SystemClock.elapsedRealtime()
    val connection = url.openConnection() as HttpsURLConnection
    try {
      connection.sslSocketFactory = host.socketFactory
      // No SAN check by design (see README threat model): anchor-only trust + host allowlist replace it.
      connection.hostnameVerifier = HostnameVerifier { hostname, _ -> hostname.equals(url.host, ignoreCase = true) }
      connection.instanceFollowRedirects = false
      connection.useCaches = false
      val timeout = if (request.timeoutMs > 0) request.timeoutMs else DEFAULT_TIMEOUT_MS
      connection.connectTimeout = timeout
      connection.readTimeout = timeout
      connection.requestMethod = method
      request.headers.forEach { (name, value) -> connection.setRequestProperty(name, value) }
      // HttpURLConnection turns GET into POST when doOutput is set, so GET/HEAD never send a body.
      val body = request.body?.takeIf { method != "GET" && method != "HEAD" }?.toByteArray(Charsets.UTF_8)
      if (body != null) {
        connection.doOutput = true
        connection.setFixedLengthStreamingMode(body.size)
      }

      connection.connect()
      if (host.pins.isNotEmpty()) checkPins(connection, host)
      body?.let { bytes -> connection.outputStream.use { it.write(bytes) } }

      val status = connection.responseCode
      val stream = if (status >= 400) connection.errorStream else connection.inputStream
      val text = stream?.use { it.readBytes().toString(Charsets.UTF_8) } ?: ""
      val headers = connection.headerFields
        .mapNotNull { (name, values) -> name?.let { it.lowercase() to values.joinToString(", ") } } // null key = status line
        .toMap()
      if (debug) Log.d(TAG, "$method ${request.url} -> $status in ${SystemClock.elapsedRealtime() - started} ms")
      return mapOf("status" to status, "headers" to headers, "body" to text)
    } finally {
      connection.disconnect()
    }
  }

  private fun checkPins(connection: HttpsURLConnection, host: PinnedHost) {
    val served = connection.serverCertificates.filterIsInstance<X509Certificate>()
    val got = validatedChain(served, host.anchors).map { Base64.encodeToString(spkiSha256(it), Base64.NO_WRAP) }
    if (got.none { it in host.pins }) {
      throw CodedException(
        ERR_UNTRUSTED,
        "SPKI pin mismatch: got ${got.joinToString()}, expected one of ${host.pins.joinToString()}",
        null
      )
    }
    if (debug) Log.d(TAG, "SPKI pin matched for ${connection.url.host}")
  }
}

/** Enforces TLS 1.2 as minimum: API 24-28 still enable TLS 1.0/1.1 by default. */
private class Tls12SocketFactory(private val delegate: SSLSocketFactory) : SSLSocketFactory() {
  private fun Socket.tls12(): Socket = apply {
    if (this is SSLSocket) enabledProtocols = enabledProtocols.filter { it != "TLSv1" && it != "TLSv1.1" && it != "SSLv3" }.toTypedArray()
  }

  override fun getDefaultCipherSuites(): Array<String> = delegate.defaultCipherSuites
  override fun getSupportedCipherSuites(): Array<String> = delegate.supportedCipherSuites
  override fun createSocket(): Socket = delegate.createSocket().tls12()
  override fun createSocket(s: Socket, host: String, port: Int, autoClose: Boolean): Socket =
    delegate.createSocket(s, host, port, autoClose).tls12()
  override fun createSocket(host: String, port: Int): Socket = delegate.createSocket(host, port).tls12()
  override fun createSocket(host: String, port: Int, localHost: InetAddress, localPort: Int): Socket =
    delegate.createSocket(host, port, localHost, localPort).tls12()
  override fun createSocket(host: InetAddress, port: Int): Socket = delegate.createSocket(host, port).tls12()
  override fun createSocket(address: InetAddress, port: Int, localAddress: InetAddress, localPort: Int): Socket =
    delegate.createSocket(address, port, localAddress, localPort).tls12()
}
