// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/tests/fixtures/features.ts @ 9.3.1.
import { coreFeatures } from '../../src/index.ts'
import { emberReactivityBindings } from '../../src/store-reactivity-bindings.ts'
import type { CoreFeatures, TableFeatures, ValidateFeatureSlots } from '../../src/index.ts'

/**
 * `tableFeatures` for tests: injects the core features plus the store
 * reactivity bindings that `constructTable` requires, so each test file only
 * declares the features, row model factories, and fn registries it tests.
 */
export function testFeatures<TFeatures extends TableFeatures>(
  features: TFeatures & ValidateFeatureSlots<TFeatures>,
): CoreFeatures & TFeatures {
  return {
    ...coreFeatures,
    coreReactivityFeature: emberReactivityBindings(),
    ...features,
  }
}
