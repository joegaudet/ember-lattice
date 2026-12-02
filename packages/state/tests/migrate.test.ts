import { describe, expect, it, vi } from 'vitest'
import fc from 'fast-check'
import { applyGridState, gridState, migrate, SCHEMA_VERSION } from '../src/index.ts'
import { gridStateArb } from './arbitraries.ts'
import { makeTable } from './fixtures.ts'

describe('migrate', () => {
  it('upgrades one version at a time, in order', () => {
    const calls: number[] = []
    const migrations = {
      1: (s: Record<string, unknown>) => (calls.push(1), { ...s, sort: s['sortBy'] }),
      2: (s: Record<string, unknown>) => {
        calls.push(2)
        const { sort, sortBy: _sortBy, ...rest } = s
        return { ...rest, sorting: sort }
      },
    }
    const out = migrate(
      { v: 1, sortBy: [{ id: 'a', desc: false }] },
      { migrations, version: 3, warn: () => {} },
    )
    expect(calls).toEqual([1, 2])
    expect(out).toEqual({ v: 3, sorting: [{ id: 'a', desc: false }] })
  })

  it('drops an unknown key, and only that key, with a warning', () => {
    const warn = vi.fn()
    const out = migrate({ v: SCHEMA_VERSION, sorting: [], pivot: { on: 'x' } }, { warn })
    expect(out).toEqual({ v: SCHEMA_VERSION, sorting: [] })
    expect(warn).toHaveBeenCalledOnce()
    expect(warn.mock.calls[0]![0]).toContain('pivot')
  })

  it('drops a key with a value of the wrong shape, and keeps the others', () => {
    const warn = vi.fn()
    const out = migrate(
      {
        v: SCHEMA_VERSION,
        sorting: [{ id: 'a', desc: 'yes' }],
        pagination: { pageIndex: -1, pageSize: 10 },
        columnOrder: ['a', 'b'],
        expanded: true,
        activeCell: null,
        scroll: { top: 10, left: 0 },
      },
      { warn },
    )
    expect(out).toEqual({
      v: SCHEMA_VERSION,
      columnOrder: ['a', 'b'],
      expanded: true,
      activeCell: null,
      scroll: { top: 10, left: 0 },
    })
    expect(warn).toHaveBeenCalledTimes(2)
  })

  it('gives undefined for a value that is not a state, and never throws', () => {
    for (const bad of [null, 3, 'x', [], {}, { v: 'one' }, { v: 0 }]) {
      expect(migrate(bad, { warn: () => {} })).toBeUndefined()
    }
  })

  it('does not change a valid state (property)', () => {
    fc.assert(
      fc.property(gridStateArb, state => {
        expect(migrate(state, { warn: () => {} })).toEqual(state)
      }),
    )
  })

  it('apply(read(state)) is stable (property)', () => {
    fc.assert(
      fc.property(gridStateArb, state => {
        const a = makeTable()
        applyGridState(a, state)
        const once = gridState(a)
        const b = makeTable()
        applyGridState(b, migrate(JSON.parse(JSON.stringify(once)), { warn: () => {} })!)
        expect(gridState(b)).toEqual(once)
      }),
      { numRuns: 50 },
    )
  })
})
