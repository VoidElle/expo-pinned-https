package expo.modules.pinnedhttps

import expo.modules.kotlin.modules.Module
import expo.modules.kotlin.modules.ModuleDefinition

class ExpoPinnedHttpsModule : Module() {
  override fun definition() = ModuleDefinition {
    Name("ExpoPinnedHttps")

    AsyncFunction("setValueAsync") { value: String ->
    }

    Class(ExpoPinnedHttpsModuleSharedObject::class) {
      Constructor {
        val instance = ExpoPinnedHttpsModuleSharedObject(appContext)
        return@Constructor instance
      }

      Property("count")
        .get { ref: ExpoPinnedHttpsModuleSharedObject ->
          ref.count
        }
        .set { ref: ExpoPinnedHttpsModuleSharedObject, count: Int ->
          ref.count = count
        }
    }
  }
}
