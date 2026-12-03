package expo.modules.selfsignedhttps

import expo.modules.kotlin.functions.Coroutine
import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition
import expo.modules.kotlin.records.Field
import expo.modules.kotlin.records.Record

class HostConfig : Record {
  @Field val host: String = ""
  @Field val certificates: List<String> = emptyList()
  @Field val pins: List<String> = emptyList()
}

class PinnedClientConfig : Record {
  @Field val hosts: List<HostConfig> = emptyList()
  @Field val debug: Boolean = false
}

class PinnedRequest : Record {
  @Field val url: String = ""
  @Field val method: String = "GET"
  @Field val headers: Map<String, String> = emptyMap()
  @Field val body: String? = null
  @Field val timeoutMs: Int = 0
}

class ExpoSelfSignedHttpsModule : Module() {
  override fun definition() = ModuleDefinition {
    Name("ExpoSelfSignedHttps")

    Class(PinnedClient::class) {
      Constructor { config: PinnedClientConfig ->
        PinnedClient(appContext, config)
      }

      AsyncFunction("request") Coroutine { client: PinnedClient, request: PinnedRequest ->
        client.request(request)
      }
    }
  }
}
