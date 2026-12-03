// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/store-reactivity-bindings.ts @ 9.3.1.
// Lattice change: the atoms are Glimmer atoms from `./reactivity/atom.ts`, not `@tanstack/store`.
import { batch, createAtom, untrack } from './reactivity/atom.ts'
import type { TableReactivityBindings } from './core/reactivity/coreReactivityFeature.types.ts'

/**
 * Glimmer reactivity for `constructTable`. Each state slice is a Lattice `Atom` (one Glimmer
 * tag), each derived value is a Glimmer cache. `createOptionsStore: true` makes
 * `table.options` an atom too, so derived atoms that read the options recompute.
 *
 * @example
 * ```ts
 * import { constructTable, tableFeatures, emberReactivityBindings } from '@ember-lattice/core'
 *
 * const table = constructTable({
 *   features: tableFeatures({ coreReactivityFeature: emberReactivityBindings() }),
 *   // ...
 * })
 * ```
 */
export function emberReactivityBindings(): TableReactivityBindings {
  return {
    createOptionsStore: true,
    wrapExternalAtoms: false,
    addSubscription: () => {
      throw new Error('Feature not supported in current reactivity implementation')
    },
    unmount: () => {
      throw new Error('Feature not supported in current reactivity implementation')
    },
    batch,
    schedule: fn => queueMicrotask(fn),
    untrack,
    createReadonlyAtom: (fn, options) => {
      return createAtom(() => fn(), {
        compare: options?.compare,
      })
    },
    createWritableAtom: (value, options) => {
      return createAtom(value, {
        compare: options?.compare,
      })
    },
  }
}
