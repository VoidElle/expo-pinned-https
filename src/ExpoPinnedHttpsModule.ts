import { NativeModule, requireNativeModule } from 'expo';

import type { ExpoPinnedHttpsModuleSharedObject } from './ExpoPinnedHttpsModuleSharedObject';

declare class ExpoPinnedHttpsModule extends NativeModule<{}> {
  setValueAsync(value: string): Promise<void>;
  ExpoPinnedHttpsModuleSharedObject: typeof ExpoPinnedHttpsModuleSharedObject;
}

export default requireNativeModule<ExpoPinnedHttpsModule>('ExpoPinnedHttps');
