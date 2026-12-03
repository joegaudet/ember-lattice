// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/tests/unit/core/table/constructTable.test.ts @ 9.3.1.
import { describe, expect, it, vi } from 'vitest'
import { constructTable } from '../../../../src/index.ts'
import { table_mergeOptions } from '../../../../src/static-functions.ts'
import { testFeatures } from '../../../fixtures/features.ts'
import type {
  RowData,
  TableFeature,
  TableFeatures,
  TableOptions,
  TableState_All,
} from '../../../../src/index.ts'

// The fields that these tests read on the table and its lifecycle atoms.
type LifecycleTable = {
  options: { lifecycleMarker?: string }
  baseAtoms: { lifecycle: { get: () => unknown; set: (value: string) => void } }
  atoms: { lifecycle: { get: () => unknown } }
  store: { state: { lifecycle?: unknown } }
  reset: () => void
  getHeaderGroups: () => unknown
  getRowModel: () => { rows: Array<{ getAllCells: () => unknown }> }
  firstInitialized?: boolean
  secondInitialized?: boolean
  apiWithoutInit?: boolean
  transientValue?: string | null
  _cellInstanceInitFns: Array<unknown>
  _columnInstanceInitFns: Array<unknown>
  _headerGroupInstanceInitFns: Array<unknown>
  _headerInstanceInitFns: Array<unknown>
  _rowInstanceInitFns: Array<unknown>
}

type TableHook = NonNullable<TableFeature['constructTableAPIs']>

// Gives a test hook that reads `LifecycleTable` the generic hook type of `TableFeature`.
const asHook = (hook: (table: LifecycleTable) => void) => hook as unknown as TableHook

const lifecycleInitialState = (initialState: Partial<TableState_All>) =>
  ({ lifecycle: 'initial', ...initialState }) as TableState_All

function makeTable(features: TableFeatures, options: Record<string, unknown>) {
  return constructTable({ features, ...options } as unknown as TableOptions<
    TableFeatures,
    RowData
  >) as unknown as LifecycleTable
}

function getterOnlyMerge<T extends object>(...sources: Array<Partial<T> | undefined>): T {
  const target = {}

  for (const source of sources) {
    if (!source) {
      continue
    }

    for (const key of Reflect.ownKeys(source)) {
      if (key in target) {
        continue
      }

      Object.defineProperty(target, key, {
        enumerable: true,
        get() {
          for (let i = sources.length - 1; i >= 0; i--) {
            const value = (sources[i] as Record<PropertyKey, unknown> | undefined)?.[key]
            if (value !== undefined) {
              return value
            }
          }
        },
      })
    }
  }

  return target as T
}

describe('constructTable', () => {
  it('runs each feature init just before its own API construction, in registration order', () => {
    const calls: Array<string> = []
    const initA = vi.fn((table: LifecycleTable) => {
      calls.push('init-a')
      expect(table.options.lifecycleMarker).toBe('available')
      expect(table.baseAtoms.lifecycle.get()).toBe('initial')
      expect(table.atoms.lifecycle.get()).toBe('initial')
      expect(table.store.state.lifecycle).toBe('initial')
      // Hooks may rely on features registered earlier: the core features'
      // APIs (like reset) are already constructed by the time this runs.
      expect(table.reset).toBeTypeOf('function')
      table.firstInitialized = true
    })
    const initB = vi.fn((table: LifecycleTable) => {
      calls.push('init-b')
      expect(table.firstInitialized).toBe(true)
      table.secondInitialized = true
    })
    const apiA = vi.fn((table: LifecycleTable) => {
      calls.push('api-a')
      // Own feature's instance data is initialized, later features' is not.
      expect(table.firstInitialized).toBe(true)
      expect(table.secondInitialized).toBeUndefined()
    })
    const apiB = vi.fn((table: LifecycleTable) => {
      calls.push('api-b')
      expect(table.firstInitialized).toBe(true)
      expect(table.secondInitialized).toBe(true)
    })
    const apiWithoutInit = vi.fn((table: LifecycleTable) => {
      calls.push('api-without-init')
      table.apiWithoutInit = true
    })
    const featureA: TableFeature = {
      getInitialState: lifecycleInitialState,
      initTableInstanceData: asHook(initA),
      constructTableAPIs: asHook(apiA),
    }
    const featureB: TableFeature = {
      initTableInstanceData: asHook(initB),
      constructTableAPIs: asHook(apiB),
    }
    const featureWithoutInit: TableFeature = {
      constructTableAPIs: asHook(apiWithoutInit),
    }
    const features = {
      ...testFeatures({}),
      featureA,
      featureB,
      featureWithoutInit,
    } as TableFeatures

    const table = makeTable(features, {
      columns: [],
      data: [],
      lifecycleMarker: 'available',
    })

    expect(calls).toEqual(['init-a', 'api-a', 'init-b', 'api-b', 'api-without-init'])
    expect(initA).toHaveBeenCalledOnce()
    expect(initB).toHaveBeenCalledOnce()
    expect(apiWithoutInit).toHaveBeenCalledOnce()
    expect(table.apiWithoutInit).toBe(true)
  })

  it('pre-computes per-instance init functions bound to their feature', () => {
    const initialized = new Set<string>()
    // Method shorthand so each hook reads `this` from the feature object,
    // proving the cached init fns are bound to their feature
    const bindingFeature = {
      marker: 'bound-feature',
      initCellInstanceData(this: { marker: string }) {
        initialized.add(`cell:${this.marker}`)
      },
      initColumnInstanceData(this: { marker: string }) {
        initialized.add(`column:${this.marker}`)
      },
      initHeaderGroupInstanceData(this: { marker: string }) {
        initialized.add(`headerGroup:${this.marker}`)
      },
      initHeaderInstanceData(this: { marker: string }) {
        initialized.add(`header:${this.marker}`)
      },
      initRowInstanceData(this: { marker: string }) {
        initialized.add(`row:${this.marker}`)
      },
    } as TableFeature
    const features = {
      ...testFeatures({}),
      bindingFeature,
    } as TableFeatures

    const table = makeTable(features, {
      columns: [{ id: 'first-name', accessorKey: 'firstName' }],
      data: [{ firstName: 'Tanner' }],
    })

    expect(table._cellInstanceInitFns).toHaveLength(1)
    expect(table._columnInstanceInitFns).toHaveLength(1)
    expect(table._headerGroupInstanceInitFns).toHaveLength(1)
    expect(table._headerInstanceInitFns).toHaveLength(1)
    expect(table._rowInstanceInitFns).toHaveLength(1)

    table.getHeaderGroups()
    table.getRowModel().rows.forEach(row => row.getAllCells())

    expect(initialized).toEqual(
      new Set([
        'cell:bound-feature',
        'column:bound-feature',
        'headerGroup:bound-feature',
        'header:bound-feature',
        'row:bound-feature',
      ]),
    )
  })

  it('resets feature-owned table data after internal atoms without rerunning initialization', () => {
    const init = vi.fn((table: LifecycleTable) => {
      table.transientValue = 'initialized'
    })
    const reset = vi.fn((table: LifecycleTable) => {
      expect(table.baseAtoms.lifecycle.get()).toBe('initial')
      expect(table.store.state.lifecycle).toBe('initial')
      table.transientValue = null
    })
    const lifecycleFeature: TableFeature = {
      getInitialState: lifecycleInitialState,
      initTableInstanceData: asHook(init),
      resetTableInstanceData: asHook(reset),
    }
    const features = {
      ...testFeatures({}),
      lifecycleFeature,
    } as TableFeatures
    const table = makeTable(features, {
      columns: [],
      data: [],
    })

    table.baseAtoms.lifecycle.set('changed')
    table.transientValue = 'changed'
    table.reset()

    expect(reset).toHaveBeenCalledOnce()
    expect(init).toHaveBeenCalledOnce()
    expect(table.transientValue).toBeNull()

    table.baseAtoms.lifecycle.set('changed-again')
    table.reset()

    expect(reset).toHaveBeenCalledTimes(2)
    expect(init).toHaveBeenCalledOnce()
  })

  it('should create a table with all core table APIs and properties', () => {
    const table = constructTable({
      features: testFeatures({}),
      columns: [],
      data: [],
    })

    expect(table).toBeDefined()
    // core table properties
    expect(table).toHaveProperty('_features')
    expect(table).toHaveProperty('_rowModelFns')
    expect(table).toHaveProperty('_rowModels')
    expect(table).toHaveProperty('initialState')
    expect(table).toHaveProperty('options')

    // column related table APIs
    expect(table).toHaveProperty('getAllFlatColumnsById')
    expect(table).toHaveProperty('getDefaultColumnDef')
    expect(table).toHaveProperty('getAllColumns')
    expect(table).toHaveProperty('getAllFlatColumns')
    expect(table).toHaveProperty('getAllLeafColumns')
    expect(table).toHaveProperty('getColumn')

    // header related table APIs
    expect(table).toHaveProperty('getHeaderGroups')
    expect(table).toHaveProperty('getFooterGroups')
    expect(table).toHaveProperty('getFlatHeaders')
    expect(table).toHaveProperty('getLeafHeaders')

    // row related table APIs
    expect(table).toHaveProperty('getRowId')
    expect(table).toHaveProperty('getRow')

    // table APIs
    expect(table).toHaveProperty('getCoreRowModel')
    expect(table).toHaveProperty('getRowModel')
    expect(table).toHaveProperty('reset')
    expect(table).toHaveProperty('setOptions')
    expect(table).toHaveProperty('store') // state is managed via store in v9
  })

  it('preserves static options without mutating mergeOptions results', () => {
    const features = testFeatures({})
    const atoms = {}
    const initialState = {}
    const data: Array<{ id: number }> = []
    const nextData = [{ id: 1 }]
    const nextFeatures = testFeatures({})
    const nextAtoms = {}
    const nextInitialState = {}

    const table = constructTable<typeof features, { id: number }>({
      features,
      atoms,
      initialState,
      columns: [],
      data,
      mergeOptions: (defaultOptions, options) => getterOnlyMerge(defaultOptions, options),
    })

    expect(() => {
      table.setOptions(prev => ({
        ...prev,
        data: nextData,
        features: nextFeatures,
        atoms: nextAtoms,
        initialState: nextInitialState,
      }))
    }).not.toThrow()

    expect(table.options.data).toBe(nextData)
    expect(table.options.features).toBe(features)
    expect(table.options.atoms).toBe(atoms)
    expect(table.options.initialState).toBe(initialState)
  })
})

describe('table_mergeOptions', () => {
  it('should shallow-merge options while restoring static options', () => {
    const features = testFeatures({})
    const atoms = {}
    const initialState = {}
    const table = constructTable<typeof features, { id: number }>({
      features,
      atoms,
      initialState,
      columns: [],
      data: [],
    })

    const nextData = [{ id: 1 }]
    const merged = table_mergeOptions(table, {
      ...table.options,
      data: nextData,
      features: testFeatures({}),
      atoms: {},
      initialState: {},
    })

    expect(merged.data).toBe(nextData)
    // static options are restored from the original table options
    expect(merged.features).toBe(features)
    expect(merged.atoms).toBe(atoms)
    expect(merged.initialState).toBe(initialState)
  })

  it('should delegate to options.mergeOptions and preserve getters', () => {
    const features = testFeatures({})
    const table = constructTable<typeof features, { id: number }>({
      features,
      columns: [],
      data: [],
      mergeOptions: (defaultOptions, options) => getterOnlyMerge(defaultOptions, options),
    })

    const nextData = [{ id: 1 }]
    const merged = table_mergeOptions(table, {
      ...table.options,
      data: nextData,
    })

    expect(merged.data).toBe(nextData)
    expect(merged.features).toBe(features)
  })
})
