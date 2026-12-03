import ExpoModulesCore
import Foundation
import OSLog
import Security

// Console.app / Xcode: filter subsystem "ExpoSelfSignedHttps". Values are public so they are readable on a release build.
let pinnedLog = Logger(subsystem: "ExpoSelfSignedHttps", category: "https")

struct PinnedHost {
  let anchors: [SecCertificate]
  let pins: Set<String>
}

/// One client = one ephemeral URLSession + its trusted hosts. No global state.
public final class PinnedClient: SharedObject {
  private let hosts: [String: PinnedHost]
  private let debug: Bool
  private let session: URLSession

  init(config: PinnedClientConfig) throws {
    var hosts: [String: PinnedHost] = [:]
    for host in config.hosts {
      var anchors: [SecCertificate] = []
      for (index, pem) in host.certificates.enumerated() {
        guard let certificate = pinnedCertificate(fromPEM: pem) else {
          throw pinnedError("ERR_SELF_SIGNED_HTTPS_BAD_CONFIG", "certificates[\(index)] of host \(host.host) is not a valid PEM X.509 certificate")
        }
        anchors.append(certificate)
      }
      hosts[host.host.lowercased()] = PinnedHost(anchors: anchors, pins: Set(host.pins))
    }
    self.hosts = hosts
    self.debug = config.debug
    let configuration = URLSessionConfiguration.ephemeral
    configuration.tlsMinimumSupportedProtocolVersion = .TLSv12
    configuration.httpCookieStorage = nil
    configuration.httpShouldSetCookies = false
    configuration.urlCache = nil
    configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
    // No session delegate: each task gets its own PinnedTaskDelegate, so trust failures stay per task.
    self.session = URLSession(configuration: configuration)
    super.init()
  }

  // Not in sharedObjectWillRelease: JS may drop the client while a request is still queued
  // (`createPinnedClient(...).request(...)`), and a task on an invalidated session throws an ObjC exception.
  // A running request() retains self, so deinit runs only after the last one.
  deinit {
    session.finishTasksAndInvalidate()
  }

  func request(_ options: PinnedRequest) async throws -> PinnedResponse {
    guard let url = URL(string: options.url), url.scheme?.lowercased() == "https",
          let host = url.host?.lowercased(), let pinnedHost = hosts[host] else {
      pinnedLog.error("Refused URL \(options.url, privacy: .public)")
      throw pinnedError("ERR_SELF_SIGNED_HTTPS_BAD_URL", "Only https URLs to a configured host are allowed: \(options.url)")
    }
    var request = URLRequest(url: url)
    request.httpMethod = options.method.uppercased()
    request.timeoutInterval = options.timeoutMs > 0 ? options.timeoutMs / 1000 : 60
    options.headers.forEach { request.setValue($1, forHTTPHeaderField: $0) }
    request.httpBody = options.body?.data(using: .utf8)

    if debug {
      pinnedLog.info("--> \(request.httpMethod ?? "", privacy: .public) \(url.absoluteString, privacy: .public) (timeout \(request.timeoutInterval)s)")
    }
    let delegate = PinnedTaskDelegate(host: host, pinnedHost: pinnedHost, debug: debug)
    let data: Data
    let response: URLResponse
    do {
      (data, response) = try await session.data(for: request, delegate: delegate)
    } catch let error as URLError {
      let trustFailure = delegate.trustFailure
      let code = pinnedErrorCode(error, trustFailure: trustFailure)
      // The delegate's reason is the useful part: URLSession only reports "cancelled" for a refused challenge.
      let message = "\(error.localizedDescription) [URLError \(error.code.rawValue)]" + (trustFailure.map { " [trust: \($0)]" } ?? "")
      pinnedLog.error("<-- \(code, privacy: .public) \(url.absoluteString, privacy: .public): \(message, privacy: .public)")
      throw pinnedError(code, message)
    } catch {
      pinnedLog.error("<-- ERR_SELF_SIGNED_HTTPS_NETWORK \(url.absoluteString, privacy: .public): \(error.localizedDescription, privacy: .public)")
      throw pinnedError("ERR_SELF_SIGNED_HTTPS_NETWORK", error.localizedDescription)
    }
    guard let http = response as? HTTPURLResponse else {
      throw pinnedError("ERR_SELF_SIGNED_HTTPS_NETWORK", "No HTTP response")
    }
    if debug {
      pinnedLog.info("<-- \(http.statusCode) \(url.absoluteString, privacy: .public) (\(data.count) bytes)")
    }
    let result = PinnedResponse()
    result.status = http.statusCode
    http.allHeaderFields.forEach { key, value in result.headers["\(key)".lowercased()] = "\(value)" }
    result.body = String(data: data, encoding: .utf8) ?? ""
    return result
  }
}

func pinnedErrorCode(_ error: URLError, trustFailure: String?) -> String {
  switch error.code {
  case .timedOut:
    return "ERR_SELF_SIGNED_HTTPS_TIMEOUT"
  case .cancelled where trustFailure != nil:
    return "ERR_SELF_SIGNED_HTTPS_UNTRUSTED"
  case .secureConnectionFailed, .serverCertificateUntrusted, .serverCertificateHasBadDate,
       .serverCertificateHasUnknownRoot, .serverCertificateNotYetValid:
    return "ERR_SELF_SIGNED_HTTPS_UNTRUSTED"
  default:
    return "ERR_SELF_SIGNED_HTTPS_NETWORK"
  }
}

/// Per-task delegate (iOS 15+ `data(for:delegate:)`): owns the trust check, the refusal reason and redirect blocking.
final class PinnedTaskDelegate: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
  private let host: String
  private let pinnedHost: PinnedHost
  private let debug: Bool
  private let lock = NSLock()
  private var _trustFailure: String?

  var trustFailure: String? {
    lock.lock(); defer { lock.unlock() }
    return _trustFailure
  }

  init(host: String, pinnedHost: PinnedHost, debug: Bool) {
    self.host = host
    self.pinnedHost = pinnedHost
    self.debug = debug
  }

  func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    didReceive challenge: URLAuthenticationChallenge,
    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
  ) {
    let space = challenge.protectionSpace
    let reason: String?
    if space.authenticationMethod != NSURLAuthenticationMethodServerTrust {
      reason = "unexpected challenge \(space.authenticationMethod)"
    } else if space.host.lowercased() != host {
      reason = "host \(space.host) is not configured"
    } else if let trust = space.serverTrust {
      reason = pinnedTrustFailure(trust, anchors: pinnedHost.anchors, pins: pinnedHost.pins)
    } else {
      reason = "no server trust in the challenge"
    }
    guard let reason else {
      if debug { pinnedLog.info("Trust OK for \(space.host, privacy: .public)") }
      completionHandler(.useCredential, URLCredential(trust: space.serverTrust!))
      return
    }
    pinnedLog.error("Trust refused for \(space.host, privacy: .public): \(reason, privacy: .public)")
    lock.lock(); _trustFailure = reason; lock.unlock()
    completionHandler(.cancelAuthenticationChallenge, nil)
  }

  // Redirects are not followed: the 3xx resolves as a normal response and the caller decides.
  func urlSession(
    _ session: URLSession,
    task: URLSessionTask,
    willPerformHTTPRedirection response: HTTPURLResponse,
    newRequest request: URLRequest,
    completionHandler: @escaping (URLRequest?) -> Void
  ) {
    if debug {
      pinnedLog.info("Redirect \(response.statusCode) to \(request.url?.absoluteString ?? "nil", privacy: .public) not followed")
    }
    completionHandler(nil)
  }

  // Network timings and negotiated TLS parameters, to tell a slow network from a TLS problem.
  func urlSession(_ session: URLSession, task: URLSessionTask, didFinishCollecting metrics: URLSessionTaskMetrics) {
    guard debug else { return }
    for transaction in metrics.transactionMetrics {
      let ms = { (from: Date?, to: Date?) -> String in
        guard let from, let to else { return "n/a" }
        return "\(Int(to.timeIntervalSince(from) * 1000))ms"
      }
      let tls = transaction.negotiatedTLSProtocolVersion.map { String(format: "0x%04X", $0.rawValue) } ?? "none"
      let cipher = transaction.negotiatedTLSCipherSuite.map { String(format: "0x%04X", $0.rawValue) } ?? "none"
      pinnedLog.info(
        "Metrics \(transaction.request.url?.absoluteString ?? "nil", privacy: .public): tls \(tls, privacy: .public), cipher \(cipher, privacy: .public), connect \(ms(transaction.connectStartDate, transaction.connectEndDate), privacy: .public), handshake \(ms(transaction.secureConnectionStartDate, transaction.secureConnectionEndDate), privacy: .public), request->response \(ms(transaction.requestStartDate, transaction.responseEndDate), privacy: .public), reused \(transaction.isReusedConnection), remote \(transaction.remoteAddress ?? "nil", privacy: .public):\(transaction.remotePort ?? 0)"
      )
    }
    pinnedLog.info("Task total \(Int(metrics.taskInterval.duration * 1000))ms, redirects \(metrics.redirectCount)")
  }
}
