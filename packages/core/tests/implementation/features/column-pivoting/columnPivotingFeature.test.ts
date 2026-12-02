import { describe, expect, it } from 'vitest'
import {
  columnFilteringFeature,
  columnGroupingFeature,
  columnPivotingFeature,
  constructTable,
  aggregationFn_sum,
  createFilteredRowModel,
  createGroupedRowModel,
  filterFn_equals,
  rowAggregationFeature,
} from '../../../../src/index.ts'
import { testFeatures } from '../../../fixtures/features.ts'
// The built protocol, as the other packages use it (`pnpm build` makes it). Its source is
// outside the core `rootDir`.
import { evaluate } from '../../../../../protocol/dist/index.js'
import type { AllowList, RowsRequest } from '../../../../../protocol/dist/index.js'
import type { ColumnPivotingState } from '../../../../src/index.ts'

// A type alias, so it fits the protocol `Row` index signature.
type Sale = {
  id: number
  region: string | null
  product: string | null
  quarter: string
  sales: number | null
  units: number
}

const data: Sale[] = [
  { id: 1, region: 'West', product: 'b', quarter: 'Q2', sales: 10, units: 1 },
  { id: 2, region: 'East', product: 'a', quarter: 'Q1', sales: 20, units: 2 },
  { id: 3, region: 'West', product: 'a', quarter: 'Q1', sales: null, units: 3 },
  { id: 4, region: null, product: 'B', quarter: 'Q1', sales: 5, units: 4 },
  { id: 5, region: 'East', product: null, quarter: 'Q2', sales: 7, units: 5 },
  { id: 6, region: 'West', product: 'b', quarter: 'Q2', sales: 1.5, units: 6 },
  { id: 7, region: 'East', product: 'a', quarter: 'Q1', sales: 2, units: 7 },
]

const allowList: AllowList = [
  { name: 'id', type: 'number', key: true },
  { name: 'region', type: 'string', group: true },
  { name: 'product', type: 'string', group: true },
  { name: 'quarter', type: 'string', group: true, filter: ['eq'] },
  { name: 'sales', type: 'number', aggregate: ['sum', 'avg', 'min', 'max', 'count'] },
  { name: 'units', type: 'number', aggregate: ['sum', 'avg', 'min', 'max', 'count'] },
]

const values: ColumnPivotingState['values'] = [
  { column: 'sales', fn: 'sum' },
  { column: 'units', fn: 'avg' },
  { column: 'sales', fn: 'count', as: 'n' },
  { column: 'units', fn: 'max' },
  { column: 'sales', fn: 'min' },
]

function table(grouping: string[], rows: Sale[] = data) {
  const features = testFeatures({
    columnFilteringFeature,
    columnGroupingFeature,
    columnPivotingFeature,
    filteredRowModel: createFilteredRowModel(),
  })
  return constructTable({
    features,
    data: rows,
    columns: ['id', 'region', 'product', 'quarter', 'sales', 'units'].map(k => ({
      accessorKey: k,
      filterFn: filterFn_equals,
    })),
    initialState: {
      grouping,
      columnPivoting: { enabled: true, by: ['product', 'quarter'], values },
    },
  })
}

function request(by: string[]): RowsRequest {
  return {
    v: 1,
    range: { start: 0, end: 1000 },
    sort: [],
    filter: null,
    group: { by, keys: [] },
    aggregate: [],
    pivot: { by: ['product', 'quarter'], values },
  }
}

describe('columnPivotingFeature: parity with the protocol evaluate()', () => {
  it('gives the same pivot columns and group rows for the root level of a group', () => {
    const expected = evaluate(request(['region']), data, allowList)
    const result = table(['region']).getPivotResult()!
    expect(result.columns).toEqual(expected.pivotColumns)
    expect(result.rows).toEqual(expected.rows)
  })

  it('gives the same single pivot row with no group', () => {
    const expected = evaluate(request([]), data, allowList)
    const result = table([]).getPivotResult()!
    expect(result.columns).toEqual(expected.pivotColumns)
    expect(result.rows).toEqual(expected.rows)
  })

  it('pivots only the filtered rows, as a protocol filter does', () => {
    const t = table(['region'])
    t.setColumnFilters([{ id: 'quarter', value: 'Q1' }])
    const expected = evaluate(
      { ...request(['region']), filter: { column: 'quarter', op: 'eq', value: 'Q1' } },
      data,
      allowList,
    )
    expect(t.getPivotResult()!.rows).toEqual(expected.rows)
  })
})

describe('columnPivotingFeature: state and result columns', () => {
  it('gives no result when pivot mode is off, and updates with the state', () => {
    const t = table(['region'])
    t.setColumnPivoting(old => ({ ...old, enabled: false }))
    expect(t.getPivotResult()).toBeUndefined()
    t.setColumnPivoting(old => ({ ...old, enabled: true, by: ['quarter'] }))
    expect(t.getPivotResult()!.columns.map(c => c.keys)).toEqual([
      ['Q1'],
      ['Q1'],
      ['Q1'],
      ['Q1'],
      ['Q1'],
      ['Q2'],
      ['Q2'],
      ['Q2'],
      ['Q2'],
      ['Q2'],
    ])
    t.resetColumnPivoting(true)
    expect(t.atoms.columnPivoting.get()).toEqual({ enabled: false, by: [], values: [] })
  })

  it('makes header groups: one level for each pivot column, then a leaf for each value', () => {
    const result = table(['region']).getPivotResult()!
    const [first] = result.columnDefs
    expect(first!.header).toBe('B')
    expect(first!.columns![0]!.header).toBe('Q1')
    expect(first!.columns![0]!.columns!.map(c => c.header)).toEqual([
      'sum(sales)',
      'avg(units)',
      'n',
      'max(units)',
      'min(sales)',
    ])
    // The result rows and columns make a table: three header rows.
    const features = testFeatures({})
    const pivoted = constructTable({
      features,
      data: result.rows,
      columns: [{ accessorKey: 'region' }, ...result.columnDefs],
    })
    expect(pivoted.getHeaderGroups()).toHaveLength(3)
    const cell = pivoted.getCoreRowModel().rows[0]!.getAllCells()[1]!
    expect(cell.getValue()).toBe(result.rows[0]![result.columns[0]!.field])
  })

  it('nests sub rows for each deeper group level', () => {
    const result = table(['region', 'quarter']).getPivotResult()!
    const west = result.rows.find(r => r['region'] === 'West')!
    expect((west['subRows'] as unknown[]).length).toBe(2)
  })
})

describe('show values as', () => {
  const sales = [
    { id: 1, region: 'East', product: 'a', quarter: 'Q1', sales: 10, units: 1 },
    { id: 2, region: 'East', product: 'b', quarter: 'Q1', sales: 30, units: 1 },
    { id: 3, region: 'West', product: 'a', quarter: 'Q1', sales: 60, units: 1 },
  ]
  const pivot = (showAs: 'percentOfGrandTotal' | 'percentOfRowTotal' | 'percentOfColumnTotal') => {
    const t = table(['region'], sales)
    t.setColumnPivoting({
      enabled: true,
      by: ['product'],
      values: [{ column: 'sales', fn: 'sum', showAs }],
    })
    const { rows, columns } = t.getPivotResult()!
    return rows.map(r => columns.map(c => r[c.field]))
  }

  it('shows a fraction of the grand total', () => {
    expect(pivot('percentOfGrandTotal')).toEqual([
      [0.1, 0.3],
      [0.6, null],
    ])
  })

  it('shows a fraction of the row total', () => {
    expect(pivot('percentOfRowTotal')).toEqual([
      [0.25, 0.75],
      [1, null],
    ])
  })

  it('shows a fraction of the column total', () => {
    expect(pivot('percentOfColumnTotal')).toEqual([
      [10 / 70, 1],
      [60 / 70, null],
    ])
  })
})

describe('the Values aggregates on group rows and the root total', () => {
  function grouped(columnPivoting: ColumnPivotingState) {
    const features = testFeatures({
      columnGroupingFeature,
      columnPivotingFeature,
      rowAggregationFeature,
      groupedRowModel: createGroupedRowModel(),
      aggregationFns: { sum: aggregationFn_sum },
    })
    return constructTable({
      features,
      data,
      columns: [
        { accessorKey: 'region' },
        { accessorKey: 'product' },
        { accessorKey: 'sales', aggregationFn: 'sum' },
        { accessorKey: 'units', aggregationFn: ['sum'] },
      ],
      initialState: { grouping: ['region'], columnPivoting },
    })
  }
  const east = (t: ReturnType<typeof grouped>) =>
    t.getGroupedRowModel().rows.find(r => r.getValue('region') === 'East')!

  it('uses the column def aggregate when the Values zone has no entry for the column', () => {
    const t = grouped({ enabled: false, by: [], values: [] })
    expect(east(t).getValue('sales')).toBe(29)
  })

  it('uses the Values aggregate, with the protocol semantics, and follows its changes', () => {
    const t = grouped({ enabled: false, by: [], values: [{ column: 'sales', fn: 'max' }] })
    expect(east(t).getValue('sales')).toBe(20)
    t.setColumnPivoting(old => ({ ...old, values: [{ column: 'sales', fn: 'avg' }] }))
    expect(east(t).getValue('sales')).toBeCloseTo(29 / 3)
    t.setColumnPivoting(old => ({ ...old, values: [{ column: 'units', fn: 'count' }] }))
    expect(east(t).getValue('units')).toBe(3)
    expect(east(t).getValue('sales')).toBe(29)
  })

  it('gives the Values aggregate to the root total, and follows its changes', () => {
    const t = grouped({ enabled: false, by: [], values: [] })
    expect(t.getColumn('sales')!.getAggregationValue()).toBe(45.5)
    t.setColumnPivoting(old => ({ ...old, values: [{ column: 'sales', fn: 'max' }] }))
    expect(t.getColumn('sales')!.getAggregationValue()).toBe(20)
  })

  it('sums with the exact sum of a typed column (`meta.columnType.sum`)', () => {
    const features = testFeatures({
      columnGroupingFeature,
      columnPivotingFeature,
      rowAggregationFeature,
      groupedRowModel: createGroupedRowModel(),
    })
    // An exact sum: the sales in cents, as a bigint.
    const sum = (values: readonly unknown[]) =>
      values.reduce<bigint>(
        (s, v) => (v === null ? s : s + BigInt(Math.round(Number(v) * 100))),
        0n,
      )
    const t = constructTable({
      features,
      data,
      columns: [
        { accessorKey: 'region' },
        { accessorKey: 'sales', meta: { columnType: { name: 'money', sum } } },
      ],
      initialState: {
        grouping: ['region'],
        columnPivoting: { enabled: false, by: [], values: [{ column: 'sales', fn: 'sum' }] },
      },
    })
    expect(t.getColumn('sales')!.getAggregationValue()).toBe(4550n)
    const west = t.getGroupedRowModel().rows.find(r => r.getValue('region') === 'West')!
    expect(west.getValue('sales')).toBe(1150n)
  })

  it('aggregates the leaf rows of a nested group level', () => {
    const t = grouped({ enabled: false, by: [], values: [{ column: 'units', fn: 'first' }] })
    t.setGrouping(['region', 'product'])
    const west = t.getGroupedRowModel().rows.find(r => r.getValue('region') === 'West')!
    expect(west.getValue('units')).toBe(1)
    expect(west.subRows.map(r => r.getValue('units'))).toEqual([1, 3])
  })
})
