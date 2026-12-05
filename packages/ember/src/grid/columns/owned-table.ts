// The table of a grid in the template form (ADR 0028). With `@data`, the grid makes and owns the
// table. Its options `data`, `columns` and `state` are live: each read gives the current value of
// the grid args and of the declarations. So a tracked change needs no `setOptions` call, and the
// grid never writes table state during render (M2 contract, section 1).
import {
  columnOrderingFeature,
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSelectionFeature,
  rowSortingFeature,
  sortFns,
  tableFeatures,
} from '@ember-lattice/core'
import is from '@sindresorhus/is'
import type { GridTable } from '../types.ts'

/**
 * The features of a template-form grid with no `@features` (DEC-4 of the template form PRD):
 * sizing, resizing, sorting, visibility, ordering, pinning and row selection. `@features` adds
 * more, for example grouping or filtering, with their row models.
 */
export const DEFAULT_GRID_FEATURES = {
  coreReactivityFeature: emberReactivityBindings(),
  columnOrderingFeature,
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  columnVisibilityFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns,
}

/** The table state, by slice. */
export type GridState = Record<string, unknown>

export interface OwnedTableSource {
  data(): ReadonlyArray<unknown>
  columns(): ReadonlyArray<object>
  state(): GridState | undefined
  features: Record<string, unknown> | undefined
  /** More table options, for a feature that has no arg (`@tableOptions`). */
  options: Record<string, unknown> | undefined
  initialState: GridState
  getRowId: ((data: never, index: number) => string) | undefined
  onStateChange(): ((state: GridState) => void) | undefined
}

type Updater = unknown | ((old: unknown) => unknown)

const apply = (updater: Updater, old: unknown) =>
  is.function(updater) ? (updater as (o: unknown) => unknown)(old) : updater

const capital = (key: string) => key.charAt(0).toUpperCase() + key.slice(1)

/** Makes the live options: `data`, `columns` and `state` read the source on each read. */
function makeLive(options: object, source: OwnedTableSource) {
  Object.defineProperties(options, {
    data: { configurable: true, enumerable: true, get: () => source.data() },
    columns: { configurable: true, enumerable: true, get: () => source.columns() },
    state: { configurable: true, enumerable: true, get: () => source.state() },
  })
}

export function makeOwnedTable(source: OwnedTableSource): GridTable {
  const features = tableFeatures({ ...DEFAULT_GRID_FEATURES, ...source.features })
  const table = constructTable({
    ...source.options,
    features,
    data: [],
    columns: [],
    initialState: source.initialState,
    ...(source.getRowId && { getRowId: source.getRowId }),
  } as Parameters<typeof constructTable>[0])

  const internal = table as unknown as {
    options: Record<string, unknown>
    initialState: GridState
    atoms: Record<string, { get(): unknown }>
    setOptions(updater: Updater): void
  }
  makeLive(internal.options, source)

  // `setOptions` makes a new options object: the new one gets the live options too.
  const setOptions = internal.setOptions.bind(table)
  internal.setOptions = (updater: Updater) => {
    setOptions(updater)
    makeLive(internal.options, source)
  }

  // `@onStateChange` gets the whole state after each change of a slice.
  const keys = Object.keys(internal.initialState)
  const snapshot = () => Object.fromEntries(keys.map(key => [key, internal.atoms[key]?.get()]))
  for (const key of keys) {
    const name = `on${capital(key)}Change`
    const own = internal.options[name]
    if (typeof own !== 'function') continue
    internal.options[name] = (updater: Updater) => {
      const next = apply(updater, internal.atoms[key]?.get())
      ;(own as (u: Updater) => void)(updater)
      source.onStateChange()?.({ ...snapshot(), [key]: next })
    }
  }
  return table as unknown as GridTable
}
