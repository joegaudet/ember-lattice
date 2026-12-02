// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/tests/unit/core/renderPhaseReactivity.test.ts @ 9.3.1.
import { afterEach, describe, expect, it, vi } from 'vitest'
import { batch, createAtom } from '../../../src/reactivity/atom.ts'
import { constructTable, rowSortingFeature } from '../../../src/index.ts'
import { createRenderPhaseSource, renderPhaseReactivity } from '../../../src/reactivity.ts'
import {
  table_publishExternalState,
  table_setOptions,
  table_syncExternalStateToBaseAtoms,
} from '../../../src/static-functions.ts'
import { testFeatures } from '../../fixtures/features.ts'
import type { RowData, SortingState, Table_Internal } from '../../../src/index.ts'

const features = testFeatures({
  rowSortingFeature,
})

function makeDeferredTable() {
  const bindings = renderPhaseReactivity({ createAtom, batch })
  const table = constructTable({
    features: {
      ...features,
      coreReactivityFeature: bindings,
    },
    columns: [],
    data: [],
  })

  return {
    bindings,
    table,
    internalTable: table as unknown as Table_Internal<typeof features, RowData>,
  }
}

afterEach(() => {
  vi.restoreAllMocks()
})

describe('renderPhaseReactivity bindings', () => {
  it('invokes the commit hook on publish, including when nothing is published', () => {
    const { bindings, internalTable } = makeDeferredTable()
    const commitSpy = vi.spyOn(bindings, 'commit')

    table_publishExternalState(internalTable, {
      sorting: [{ id: 'a', desc: false }],
    })
    expect(commitSpy).toHaveBeenCalledTimes(1)

    // Publishing options with no controlled state still bumps the commit
    // version so ownership releases invalidate subscribers.
    table_publishExternalState(internalTable, null)
    expect(commitSpy).toHaveBeenCalledTimes(2)
  })

  it('treats null capturedState as "publish nothing" and omitted as "read current options"', () => {
    const { table, internalTable } = makeDeferredTable()
    const controlled: SortingState = [{ id: 'controlled', desc: false }]

    table_setOptions(
      internalTable,
      options => ({
        ...options,
        state: { sorting: controlled },
      }),
      { syncExternalState: false },
    )

    table_syncExternalStateToBaseAtoms(internalTable, null)
    expect(table.baseAtoms.sorting.get()).toEqual([])

    table_syncExternalStateToBaseAtoms(internalTable)
    expect(table.baseAtoms.sorting.get()).toBe(controlled)
  })

  it('keeps public setOptions eager', () => {
    const { table, internalTable } = makeDeferredTable()
    const controlled: SortingState = [{ id: 'controlled', desc: false }]
    const notifications: Array<SortingState> = []
    const subscription = table.atoms.sorting.subscribe(value => {
      notifications.push(value)
    })

    table_setOptions(internalTable, options => ({
      ...options,
      state: { sorting: controlled },
    }))

    expect(table.baseAtoms.sorting.get()).toBe(controlled)
    expect(table.atoms.sorting.get()).toBe(controlled)
    expect(notifications).toEqual([controlled])

    subscription.unsubscribe()
  })

  it('suppresses semantically equal slice writes through the compare parameter', () => {
    const { table, internalTable } = makeDeferredTable()
    const sorting: SortingState = [{ id: 'a', desc: false }]

    table_syncExternalStateToBaseAtoms(internalTable, { sorting })
    const published = table.baseAtoms.sorting.get()

    const recreated = [...sorting]
    table_syncExternalStateToBaseAtoms(
      internalTable,
      { sorting: recreated },
      (currentState, externalState) =>
        JSON.stringify(currentState) === JSON.stringify(externalState),
    )

    expect(table.baseAtoms.sorting.get()).toBe(published)
  })
})

describe('createRenderPhaseSource', () => {
  it('filters against explicit commits, not speculative reads', () => {
    const listeners: Array<(value: { n: number }) => void> = []
    let snapshot = { n: 1 }
    const source = {
      get: () => snapshot,
      subscribe: (listener: (value: { n: number }) => void) => {
        listeners.push(listener)
        return { unsubscribe: () => {} }
      },
    }

    const filtered = createRenderPhaseSource(source)
    const received: Array<{ n: number }> = []
    filtered.subscribe(value => received.push(value))

    // No render has committed yet, so the notification is forwarded.
    listeners[0]!(snapshot)
    expect(received).toEqual([{ n: 1 }])

    filtered.markCommitted(snapshot)
    listeners[0]!(snapshot)
    expect(received).toHaveLength(1)

    // Reading a speculative snapshot does not move the commit baseline.
    snapshot = { n: 2 }
    expect(filtered.get()).toBe(snapshot)
    listeners[0]!(snapshot)
    expect(received).toEqual([{ n: 1 }, { n: 2 }])

    filtered.markCommitted(snapshot)
    listeners[0]!(snapshot)
    expect(received).toHaveLength(2)
  })

  it('does not filter other subscribers of the underlying source', () => {
    const atom = createAtom({ n: 0 })
    const filtered = createRenderPhaseSource(atom)

    const direct: Array<number> = []
    atom.subscribe(value => direct.push(value.n))

    filtered.markCommitted(filtered.get())
    const next = { n: 1 }
    atom.set(next)
    filtered.markCommitted(filtered.get())
    atom.set({ n: 2 })

    expect(direct).toEqual([1, 2])
  })
})
