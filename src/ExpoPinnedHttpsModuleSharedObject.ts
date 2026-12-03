import { SharedObject, useReleasingSharedObject } from 'expo';

import ExpoPinnedHttpsModule from './ExpoPinnedHttpsModule';

export declare class ExpoPinnedHttpsModuleSharedObject extends SharedObject {
  count: number;
}

/**
 * Creates a new ExpoPinnedHttpsModuleSharedObject instance.
 * You are responsible for releasing it from memory by calling `release()` when done.
 */
export function createExpoPinnedHttpsModuleSharedObject(): ExpoPinnedHttpsModuleSharedObject {
  return new ExpoPinnedHttpsModule.ExpoPinnedHttpsModuleSharedObject();
}

/**
 * A hook that creates a ExpoPinnedHttpsModuleSharedObject instance and automatically
 * releases it when the component unmounts.
 */
export function useExpoPinnedHttpsModuleSharedObject(): ExpoPinnedHttpsModuleSharedObject {
  return useReleasingSharedObject(() => new ExpoPinnedHttpsModule.ExpoPinnedHttpsModuleSharedObject(), []);
}
