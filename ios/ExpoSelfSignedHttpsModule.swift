import ExpoModulesCore

public class ExpoSelfSignedHttpsModule: Module {
  public func definition() -> ModuleDefinition {
    Name("ExpoSelfSignedHttps")

    Class(PinnedClient.self) {
      Constructor { (config: PinnedClientConfig) in
        try PinnedClient(config: config)
      }

      AsyncFunction("request") { (client: PinnedClient, options: PinnedRequest) async throws -> PinnedResponse in
        try await client.request(options)
      }
    }
  }
}

struct PinnedHostConfig: Record {
  @Field var host: String = ""
  @Field var certificates: [String] = []
  @Field var pins: [String] = []
}

struct PinnedClientConfig: Record {
  @Field var hosts: [PinnedHostConfig] = []
  @Field var debug: Bool = false
}

struct PinnedRequest: Record {
  @Field var url: String = ""
  @Field var method: String = "GET"
  @Field var headers: [String: String] = [:]
  @Field var body: String? = nil
  @Field var timeoutMs: Double = 0
}

struct PinnedResponse: Record {
  @Field var status: Int = 0
  @Field var headers: [String: String] = [:]
  @Field var body: String = ""
}

func pinnedError(_ code: String, _ message: String) -> Exception {
  Exception(name: "PinnedHttpsError", description: message, code: code)
}
