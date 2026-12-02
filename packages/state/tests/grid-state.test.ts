import { describe, expect, it } from 'vitest'
import { applyGridState, gridState, SCHEMA_VERSION } from '../src/index.ts'
import { makeTable } from './fixtures.ts'

describe('gridState', () => {
  it('reads every persistable slice, with the schema version', () => {
    const table = makeTable()
    table.setSorting([{ id: 'a', desc: true }])
    table.setColumnVisibility({ b: false })
    table.setGlobalFilter('ada') // an unset global filter is `undefined`, which JSON cannot hold
    const state = gridState(table)
    expect(state.v).toBe(SCHEMA_VERSION)
    expect(state.sorting).toEqual([{ id: 'a', desc: true }])
    expect(state.columnVisibility).toEqual({ b: false })
    expect(Object.keys(state).sort()).toEqual([
      'columnFilters',
      'columnOrder',
      'columnPinning',
      'columnSizing',
      'columnVisibility',
      'expanded',
      'globalFilter',
      'grouping',
      'pagination',
      'rowSelection',
      'sorting',
      'v',
    ])
  })

  it('applyGridState sets each slice back on another table', () => {
    const a = makeTable()
    a.setColumnOrder(['c', 'b', 'a'])
    a.setColumnPinning({ start: ['a'], end: [] })
    a.setColumnSizing({ a: 120 })
    a.setColumnFilters([{ id: 'b', value: 'x' }])
    a.setGlobalFilter('find')
    a.setGrouping(['c'])
    a.setExpanded({ r1: true })
    a.setRowSelection({ r2: true })
    a.setPagination({ pageIndex: 2, pageSize: 50 })
    const b = makeTable()
    applyGridState(b, gridState(a))
    expect(gridState(b)).toEqual(gridState(a))
  })

  it('reads and applies the Grid keys through a GridStateHost', () => {
    let held = { scroll: { top: 40, left: 8 }, activeCell: { rowId: 'r1', columnId: 'b' } }
    const host = { read: () => held, apply: (s: typeof held) => void (held = s) }
    const state = gridState(makeTable(), host)
    expect(state.scroll).toEqual({ top: 40, left: 8 })
    expect(state.activeCell).toEqual({ rowId: 'r1', columnId: 'b' })
    applyGridState(makeTable(), { ...state, scroll: { top: 1, left: 2 } }, host)
    expect(held.scroll).toEqual({ top: 1, left: 2 })
  })
})
