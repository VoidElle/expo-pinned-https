import ExpoModulesCore

public class ExpoPinnedHttpsModule: Module {
  public func definition() -> ModuleDefinition {
    Name("ExpoPinnedHttps")

    AsyncFunction("setValueAsync") { (value: String) in
    }

    Class(ExpoPinnedHttpsModuleSharedObject.self) {
      Constructor { () -> ExpoPinnedHttpsModuleSharedObject in
        return ExpoPinnedHttpsModuleSharedObject()
      }

      Property("count") { (ref: ExpoPinnedHttpsModuleSharedObject) -> Int in
        return ref.count
      }
      .set { (ref: ExpoPinnedHttpsModuleSharedObject, count: Int) in
        ref.count = count
      }
    }
  }
}
