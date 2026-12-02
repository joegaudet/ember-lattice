import { describe, expect, it } from 'vitest'
import fc from 'fast-check'
import {
  AgGridTranslationError,
  conformanceCases,
  evaluate,
  fromAgGrid,
  LIMITS,
  parseRowsRequest,
  agGridTree,
  toAgGrid,
  type AdvancedFilterModel,
  type FilterModel,
  type IServerSideGetRowsRequest,
  type Row,
} from '../src/index'

const { columns, rows } = conformanceCases().datasets['people']!

const agBase: IServerSideGetRowsRequest = {
  startRow: 0,
  endRow: 100,
  rowGroupCols: [],
  valueCols: [],
  pivotCols: [],
  pivotMode: false,
  groupKeys: [],
  filterModel: null,
  sortModel: [],
}
const ag = (r: Partial<IServerSideGetRowsRequest>) => fromAgGrid({ ...agBase, ...r }, { columns })
const filterOf = (filterModel: FilterModel | AdvancedFilterModel) => ag({ filterModel }).filter
/** Translate, validate against the allow-list, and run on the conformance dataset. */
const idsOf = (filterModel: FilterModel | AdvancedFilterModel) => {
  const r = parseRowsRequest(ag({ filterModel }), columns)
  if (!r.ok) throw new Error(JSON.stringify(r.errors))
  return evaluate(r.value, rows, columns).rows.map(x => x['id'])
}

describe('fromAgGrid: request', () => {
  it('maps range, sort, groups, values and keys', () => {
    expect(
      ag({
        startRow: 100,
        endRow: 200,
        sortModel: [{ colId: 'salary', sort: 'desc' }],
        rowGroupCols: [
          { id: 'dept', displayName: 'Dept', field: 'dept' },
          { id: 'active', displayName: 'Active' },
        ],
        groupKeys: ['eng', 'true'],
        valueCols: [{ id: 'salary', displayName: 'Salary', aggFunc: 'sum' }],
      }),
    ).toEqual({
      v: 1,
      range: { start: 100, end: 200 },
      sort: [{ column: 'salary', dir: 'desc' }],
      filter: null,
      group: { by: ['dept', 'active'], keys: ['eng', true] },
      aggregate: [{ column: 'salary', fn: 'sum', as: 'salary' }],
    })
  })

  it('reads undefined rows as all rows, up to the page limit', () => {
    expect(ag({ startRow: undefined, endRow: undefined }).range).toEqual({
      start: 0,
      end: LIMITS.maxPage,
    })
  })

  it('turns string group keys into numbers for number columns', () => {
    expect(
      ag({ rowGroupCols: [{ id: 'salary', displayName: 'S' }], groupKeys: ['95'] }).group.keys,
    ).toEqual([95])
    expect(() =>
      ag({ rowGroupCols: [{ id: 'salary', displayName: 'S' }], groupKeys: ['x'] }),
    ).toThrow(AgGridTranslationError)
  })

  it('maps pivot mode with pivot columns to a pivot', () => {
    const r = ag({
      pivotMode: true,
      rowGroupCols: [{ id: 'dept', displayName: 'Dept' }],
      pivotCols: [{ id: 'region', displayName: 'Region' }],
      valueCols: [{ id: 'salary', displayName: 'Salary', aggFunc: 'sum' }],
    })
    expect(r.pivot).toEqual({
      by: ['region'],
      values: [{ column: 'salary', fn: 'sum', as: 'salary' }],
    })
    expect(r.aggregate).toEqual([])
  })

  it('rejects what has no mapping', () => {
    expect(() => ag({ sortModel: [{ colId: 'salary', sort: 'asc', type: 'absolute' }] })).toThrow(
      AgGridTranslationError,
    )
    expect(() => ag({ valueCols: [{ id: 'salary', displayName: 'S' }] })).toThrow(/aggFunc/)
  })
})

describe('fromAgGrid: tree data (ADR 0022)', () => {
  const tree = conformanceCases().datasets['tree_parent']!
  const treeAg = (r: Partial<IServerSideGetRowsRequest>) =>
    fromAgGrid({ ...agBase, ...r }, { columns: tree.columns, treeData: true })

  it('maps groupKeys to the tree path, typed by the key column', () => {
    const r = treeAg({ groupKeys: ['2', '4'] })
    expect(r.tree).toEqual({ keys: [2, 4] })
    expect(r.group).toEqual({ by: [], keys: [] })
    expect(treeAg({}).tree).toEqual({ keys: [] })
    const parsed = parseRowsRequest(r, tree.columns)
    expect(parsed.ok).toBe(true)
    expect(evaluate(r, tree.rows, tree.columns).rows.map(x => x['id'])).toEqual([8, 9, 11])
  })

  it('rejects row group columns with tree data, and a key that is not a number', () => {
    expect(() => treeAg({ rowGroupCols: [{ id: 'name', displayName: 'N' }] })).toThrow(
      AgGridTranslationError,
    )
    expect(() => treeAg({ groupKeys: ['x'] })).toThrow(AgGridTranslationError)
  })

  it('without treeData, groupKeys stay group keys', () => {
    expect(fromAgGrid({ ...agBase, groupKeys: [] }).tree).toBeUndefined()
  })

  it('agGridTree gives the AG Grid tree callbacks over $count and the key', () => {
    const t = agGridTree('id')
    expect(t.treeData).toBe(true)
    expect(t.isServerSideGroup({ id: 2, $count: 2 })).toBe(true)
    expect(t.isServerSideGroup({ id: 3, $count: 0 })).toBe(false)
    expect(t.getServerSideGroupKey({ id: 2, $count: 2 })).toBe('2')
    expect(t.getChildCount({ id: 2, $count: 2 })).toBe(2)
  })
})

describe('fromAgGrid: column filter models', () => {
  it('maps text options; notContains is not(contains)', () => {
    expect(filterOf({ name: { filterType: 'text', type: 'contains', filter: 'e' } })).toEqual({
      column: 'name',
      op: 'contains',
      value: 'e',
    })
    expect(filterOf({ name: { filterType: 'text', type: 'notContains', filter: 'e' } })).toEqual({
      op: 'not',
      node: { column: 'name', op: 'contains', value: 'e' },
    })
    expect(idsOf({ name: { type: 'startsWith', filter: 'f' } })).toEqual([8])
  })

  it('maps number options; inRange is exclusive unless inRangeInclusive', () => {
    const m = { salary: { filterType: 'number', type: 'inRange', filter: 60, filterTo: 85 } }
    expect(filterOf(m)).toEqual({
      op: 'and',
      nodes: [
        { column: 'salary', op: 'gt', value: 60 },
        { column: 'salary', op: 'lt', value: 85 },
      ],
    })
    expect(fromAgGrid({ ...agBase, filterModel: m }, { inRangeInclusive: true }).filter).toEqual({
      column: 'salary',
      op: 'between',
      value: [60, 85],
    })
    expect(idsOf(m)).toEqual([4, 6, 9])
    expect(idsOf({ salary: { type: 'greaterThanOrEqual', filter: 110 } })).toEqual([1, 7, 11])
  })

  it('maps date models with dateFrom and dateTo', () => {
    expect(
      filterOf({
        hired: {
          filterType: 'date',
          type: 'lessThan',
          dateFrom: '2018-01-01 00:00:00',
          dateTo: null,
        },
      }),
    ).toEqual({
      column: 'hired',
      op: 'lt',
      value: '2018-01-01T00:00:00',
    })
    expect(
      idsOf({
        hired: {
          filterType: 'date',
          type: 'lessThan',
          dateFrom: '2018-01-01 00:00:00',
          dateTo: null,
        },
      }),
    ).toEqual([6, 9])
  })

  it('maps blank, notBlank, and empty as no condition', () => {
    expect(idsOf({ name: { type: 'blank' } })).toEqual([5, 6])
    expect(filterOf({ name: { type: 'notBlank' } })).toEqual({ column: 'name', op: 'notBlank' })
    expect(filterOf({ name: { type: 'empty' } })).toBeNull()
    expect(filterOf({ name: null })).toBeNull()
  })

  it('maps combined models by operator, and joins columns with and', () => {
    const m = {
      salary: {
        filterType: 'number',
        operator: 'OR',
        conditions: [
          { filterType: 'number', type: 'lessThan', filter: 60 },
          { filterType: 'number', type: 'greaterThan', filter: 120 },
        ],
      },
      dept: { filterType: 'text', type: 'notBlank' },
    }
    expect(filterOf(m)).toEqual({
      op: 'and',
      nodes: [
        {
          op: 'or',
          nodes: [
            { column: 'salary', op: 'lt', value: 60 },
            { column: 'salary', op: 'gt', value: 120 },
          ],
        },
        { column: 'dept', op: 'notBlank' },
      ],
    })
    expect(idsOf(m)).toEqual([8, 11])
  })

  it('maps set models, null meaning blank', () => {
    expect(idsOf({ dept: { filterType: 'set', values: ['ops', null] } })).toEqual([4, 5, 6, 9, 12])
    expect(filterOf({ dept: { filterType: 'set', values: ['ops'] } })).toEqual({
      column: 'dept',
      op: 'in',
      value: ['ops'],
    })
    expect(idsOf({ dept: { filterType: 'set', values: [] } })).toEqual([])
    expect(idsOf({ salary: { filterType: 'set', values: ['95', '50'] } })).toEqual([2, 8])
  })

  it('maps multi filter models, skipping null children', () => {
    const m = {
      name: {
        filterType: 'multi',
        filterModels: [
          null,
          { filterType: 'text', type: 'contains', filter: 'a' },
          { filterType: 'set', values: ['Ann', 'fay'] },
        ],
      },
    }
    expect(idsOf(m)).toEqual([1, 8])
    expect(filterOf({ name: { filterType: 'multi', filterModels: null } })).toBeNull()
  })

  it('rejects presets, custom options and bigint', () => {
    expect(() =>
      filterOf({
        hired: { filterType: 'date', type: 'today', dateFrom: undefined, dateTo: undefined },
      }),
    ).toThrow(AgGridTranslationError)
    expect(() => filterOf({ name: { type: 'myCustomOption', filter: 'x' } })).toThrow(
      AgGridTranslationError,
    )
    expect(() => filterOf({ id: { filterType: 'bigint', type: 'equals', filter: '1' } })).toThrow(
      AgGridTranslationError,
    )
  })
})

describe('fromAgGrid: advanced filter model', () => {
  it('maps a join tree with text, number, date, boolean and set leaves', () => {
    const m: AdvancedFilterModel = {
      filterType: 'join',
      type: 'AND',
      conditions: [
        {
          filterType: 'join',
          type: 'OR',
          conditions: [
            { filterType: 'text', colId: 'dept', type: 'equals', filter: 'eng' },
            { filterType: 'number', colId: 'salary', type: 'lessThan', filter: 60 },
          ],
        },
        { filterType: 'boolean', colId: 'active', type: 'true' },
        { filterType: 'dateString', colId: 'hired', type: 'greaterThan', filter: '2018-12-31' },
      ],
    }
    expect(filterOf(m)).toEqual({
      op: 'and',
      nodes: [
        {
          op: 'or',
          nodes: [
            { column: 'dept', op: 'eq', value: 'eng' },
            { column: 'salary', op: 'lt', value: 60 },
          ],
        },
        { column: 'active', op: 'eq', value: true },
        { column: 'hired', op: 'gt', value: '2018-12-31' },
      ],
    })
    expect(idsOf(m)).toEqual([1, 11])
  })

  it('maps a single leaf, inRange on dates, and set isAnyOf / isNoneOf', () => {
    expect(
      idsOf({
        filterType: 'date',
        colId: 'hired',
        type: 'inRange',
        filter: '2019-01-01',
        filterTo: '2020-12-31',
      }),
    ).toEqual([1, 2, 7, 10])
    expect(
      idsOf({ filterType: 'set', colId: 'region', type: 'isAnyOf', values: ['west'] }),
    ).toEqual([1, 3, 6, 7, 12])
    expect(
      idsOf({ filterType: 'set', colId: 'dept', type: 'isNoneOf', values: ['eng', null] }),
    ).toEqual([4, 5, 6, 7, 8, 10, 12])
    expect(idsOf({ filterType: 'text', colId: 'name', type: 'notBlank' })).toEqual([
      1, 2, 3, 4, 7, 8, 9, 10, 11, 12,
    ])
  })

  it('maps an empty isNoneOf to no filter', () => {
    expect(filterOf({ filterType: 'set', colId: 'dept', type: 'isNoneOf', values: [] })).toBeNull()
  })

  it('rejects a tree deeper than the filter depth limit', () => {
    let m: AdvancedFilterModel = { filterType: 'text', colId: 'name', type: 'blank' }
    for (let i = 0; i < 10_000; i++) m = { filterType: 'join', type: 'AND', conditions: [m] }
    expect(() => filterOf(m)).toThrow(AgGridTranslationError)
  })
})

describe('fromAgGrid: hostile input', () => {
  it('cannot pollute a prototype, and the allow-list rejects the column', () => {
    const filterModel = JSON.parse(
      '{"__proto__":{"filterType":"text","type":"equals","filter":"x"}}',
    ) as FilterModel
    const r = fromAgGrid({ ...agBase, filterModel })
    expect(({} as Row)['filterType']).toBeUndefined()
    const parsed = parseRowsRequest(r, columns)
    expect(parsed.ok || parsed.errors[0]!.code).toBe('unknown_column')
  })

  it('throws only AgGridTranslationError on any input', () => {
    fc.assert(
      fc.property(fc.anything(), fc.anything(), (filterModel, rest) => {
        for (const input of [{ ...agBase, filterModel }, rest]) {
          try {
            fromAgGrid(input as IServerSideGetRowsRequest)
          } catch (e) {
            expect(e).toBeInstanceOf(AgGridTranslationError)
          }
        }
      }),
      { numRuns: 1000 },
    )
  })
})

describe('toAgGrid', () => {
  it('maps rows, count and the grand total of a root request', () => {
    expect(toAgGrid({ rows: [{ id: 1 }], count: 1, total: { salary: 5 } }, agBase)).toEqual({
      rowData: [{ id: 1 }],
      rowCount: 1,
      grandTotalData: { salary: 5 },
    })
    expect(toAgGrid({ rows: [] })).toEqual({ rowData: [] })
  })

  it('sends no grand total for a child level, or without the request', () => {
    // AG Grid replaces its grand total row with any grandTotalData; a child total is not the grand total.
    const child = {
      ...agBase,
      rowGroupCols: [{ id: 'dept', displayName: 'Dept' }],
      groupKeys: ['eng'],
    }
    expect(toAgGrid({ rows: [], total: { salary: 345 } }, child)).toEqual({ rowData: [] })
    expect(toAgGrid({ rows: [], total: { salary: 345 } })).toEqual({ rowData: [] })
  })

  it('renames pivot fields to AG Grid keys joined with "_"', () => {
    const req = parseRowsRequest(
      ag({
        pivotMode: true,
        rowGroupCols: [{ id: 'dept', displayName: 'Dept' }],
        pivotCols: [{ id: 'region', displayName: 'Region' }],
        valueCols: [{ id: 'salary', displayName: 'Salary', aggFunc: 'sum' }],
      }),
      columns,
    )
    if (!req.ok) throw new Error('bad request')
    const out = toAgGrid(evaluate(req.value, rows, columns))
    expect(out.pivotResultFields).toEqual(['east_salary', 'west_salary', 'null_salary'])
    expect(out.rowData[0]).toEqual({
      dept: 'eng',
      $count: 4,
      east_salary: 95,
      west_salary: 120,
      null_salary: 130,
    })
  })
})
