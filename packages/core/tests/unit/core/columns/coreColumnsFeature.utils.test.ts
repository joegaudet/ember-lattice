// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/tests/unit/core/columns/coreColumnsFeature.utils.test.ts @ 9.3.1.
import { describe, expect, it, vi } from 'vitest'
import {
  columnGroupingFeature,
  columnOrderingFeature,
  constructTable,
} from '../../../../src/index.ts'
import {
  column_getFlatColumns,
  column_getLeafColumns,
  table_getAllColumns,
  table_getAllFlatColumns,
  table_getAllFlatColumnsById,
  table_getAllLeafColumns,
  table_getAllLeafColumnsById,
  table_getColumn,
  table_getDefaultColumnDef,
} from '../../../../src/static-functions.ts'
import { testFeatures } from '../../../fixtures/features.ts'
import type { ColumnDef } from '../../../../src/index.ts'

type Item = {
  a: string
  b: string
  c: string
}

const features = testFeatures({})

const columns: Array<ColumnDef<typeof features, Item>> = [
  {
    id: 'group',
    header: 'Group',
    columns: [
      { accessorKey: 'a', id: 'a' },
      { accessorKey: 'b', id: 'b' },
    ],
  },
  { accessorKey: 'c', id: 'c' },
]

const data: Array<Item> = [{ a: 'a1', b: 'b1', c: 'c1' }]

function makeTable() {
  return constructTable<typeof features, Item>({
    features,
    columns,
    data,
  })
}

describe('table_getAllColumns', () => {
  it('should build the nested column tree from column defs', () => {
    const table = makeTable()
    const allColumns = table_getAllColumns(table)

    expect(allColumns.map(column => column.id)).toEqual(['group', 'c'])
    expect(allColumns[0]!.columns.map(column => column.id)).toEqual(['a', 'b'])
    expect(allColumns[0]!.columns[0]!.parent?.id).toBe('group')
    expect(allColumns[0]!.columns[0]!.depth).toBe(1)
  })

  it('should preserve ordering, parents, depths, and leaf children across three levels', () => {
    const deepColumns: Array<ColumnDef<typeof features, Item>> = [
      {
        id: 'outer',
        columns: [
          {
            id: 'inner',
            columns: [
              { accessorKey: 'a', id: 'a' },
              { accessorKey: 'b', id: 'b' },
            ],
          },
          { accessorKey: 'c', id: 'c' },
        ],
      },
    ]
    const table = constructTable<typeof features, Item>({
      features,
      columns: deepColumns,
      data,
    })

    const [outer] = table_getAllColumns(table)
    const [inner, c] = outer!.columns
    const [a, b] = inner!.columns

    expect(outer!.columns.map(column => column.id)).toEqual(['inner', 'c'])
    expect(inner!.columns.map(column => column.id)).toEqual(['a', 'b'])
    expect([outer!.depth, inner!.depth, a!.depth, b!.depth, c!.depth]).toEqual([0, 1, 2, 2, 1])
    expect(inner!.parent).toBe(outer)
    expect(c!.parent).toBe(outer)
    expect(a!.parent).toBe(inner)
    expect(b!.parent).toBe(inner)
    expect(a!.columns).toEqual([])
    expect(b!.columns).toEqual([])
    expect(c!.columns).toEqual([])
  })
})

describe('column_getFlatColumns', () => {
  it('should flatten a group column with itself first', () => {
    const table = makeTable()
    const groupColumn = table.getColumn('group')!

    expect(column_getFlatColumns(groupColumn).map(column => column.id)).toEqual(['group', 'a', 'b'])
  })

  it('should return only itself for a leaf column', () => {
    const table = makeTable()
    const leafColumn = table.getColumn('c')!

    expect(column_getFlatColumns(leafColumn).map(column => column.id)).toEqual(['c'])
  })
})

describe('column_getLeafColumns', () => {
  it('should return the descendants of a group column', () => {
    const table = makeTable()
    const groupColumn = table.getColumn('group')!

    expect(column_getLeafColumns(groupColumn).map(column => column.id)).toEqual(['a', 'b'])
  })

  it('should return only itself for a leaf column', () => {
    const table = makeTable()
    const leafColumn = table.getColumn('c')!

    expect(column_getLeafColumns(leafColumn).map(column => column.id)).toEqual(['c'])
  })
})

describe('table_getAllFlatColumns / table_getAllFlatColumnsById', () => {
  it('should include group and leaf columns', () => {
    const table = makeTable()

    expect(table_getAllFlatColumns(table).map(column => column.id)).toEqual([
      'group',
      'a',
      'b',
      'c',
    ])

    const byId = table_getAllFlatColumnsById(table)
    expect(Object.keys(byId)).toEqual(['group', 'a', 'b', 'c'])
    expect(byId['a']!.id).toBe('a')
  })
})

describe('table_getAllLeafColumns / table_getAllLeafColumnsById', () => {
  it('should exclude group columns', () => {
    const table = makeTable()

    expect(table_getAllLeafColumns(table).map(column => column.id)).toEqual(['a', 'b', 'c'])

    const byId = table_getAllLeafColumnsById(table)
    expect(Object.keys(byId)).toEqual(['a', 'b', 'c'])
    expect(byId['group']).toBeUndefined()
  })
})

describe('leaf column order across optional features', () => {
  function leafIds(table: { getAllLeafColumns: () => Array<{ id: string }> }) {
    return table.getAllLeafColumns().map(column => column.id)
  }

  it('should keep definition order without the ordering or grouping features', () => {
    expect(leafIds(makeTable())).toEqual(['a', 'b', 'c'])
    expect(
      makeTable()
        .getColumn('group')!
        .getLeafColumns()
        .map(column => column.id),
    ).toEqual(['a', 'b'])
  })

  it('should move grouped columns with only the grouping feature', () => {
    const groupingFeatures = testFeatures({ columnGroupingFeature })
    const table = constructTable<typeof groupingFeatures, Item>({
      features: groupingFeatures,
      columns: [
        {
          id: 'group',
          header: 'Group',
          columns: [
            { accessorKey: 'a', id: 'a' },
            { accessorKey: 'b', id: 'b' },
          ],
        },
        { accessorKey: 'c', id: 'c' },
      ],
      data,
      initialState: { grouping: ['b'] },
    })

    expect(leafIds(table)).toEqual(['b', 'a', 'c'])
    expect(
      table
        .getColumn('group')!
        .getLeafColumns()
        .map(column => column.id),
    ).toEqual(['b', 'a'])

    table.setOptions(old => ({ ...old, groupedColumnMode: 'remove' }))
    expect(leafIds(table)).toEqual(['a', 'c'])
  })

  it('should apply column order before moving grouped columns', () => {
    const orderingFeatures = testFeatures({
      columnGroupingFeature,
      columnOrderingFeature,
    })
    const table = constructTable<typeof orderingFeatures, Item>({
      features: orderingFeatures,
      columns: [
        {
          id: 'group',
          header: 'Group',
          columns: [
            { accessorKey: 'a', id: 'a' },
            { accessorKey: 'b', id: 'b' },
          ],
        },
        { accessorKey: 'c', id: 'c' },
      ],
      data,
      initialState: { columnOrder: ['c', 'b', 'a'], grouping: ['a'] },
    })

    expect(leafIds(table)).toEqual(['a', 'c', 'b'])
  })
})

describe('table_getColumn', () => {
  it('should find group and leaf columns by id', () => {
    const table = makeTable()

    expect(table_getColumn(table, 'group')?.id).toBe('group')
    expect(table_getColumn(table, 'b')?.id).toBe('b')
  })

  it('should return undefined for unknown column ids', () => {
    const table = makeTable()

    expect(table_getColumn(table, 'missing')).toBeUndefined()
  })

  // The dev guard is `isDevelopingApp()`, which is true under Vitest (see tests/macros.test.ts).
  it('should warn for unknown column ids in a development build', () => {
    const table = makeTable()
    const warn = vi.spyOn(console, 'warn').mockImplementation(() => {})

    table_getColumn(table, 'missing')

    expect(warn).toHaveBeenCalledWith("[Table] Column with id 'missing' does not exist.")
    warn.mockRestore()
  })
})

describe('table_getDefaultColumnDef', () => {
  it('should render accessor keys as the default header', () => {
    const table = makeTable()
    const defaultColumnDef = table_getDefaultColumnDef(table)

    const header = defaultColumnDef.header as (props: object) => unknown
    expect(header({ header: { column: { columnDef: { accessorKey: 'a' } } } })).toBe('a')
    expect(
      header({
        header: {
          column: { columnDef: { accessorFn: () => 1, id: 'fn-col' } },
        },
      }),
    ).toBe('fn-col')
    expect(header({ header: { column: { columnDef: {} } } })).toBeNull()
  })

  it('should stringify values in the default cell renderer', () => {
    const table = makeTable()
    const defaultColumnDef = table_getDefaultColumnDef(table)

    const cell = defaultColumnDef.cell as (props: object) => unknown
    expect(cell({ renderValue: () => 42 })).toBe('42')
    expect(cell({ renderValue: () => null })).toBeNull()
  })

  it('should let options.defaultColumn win', () => {
    const table = constructTable<typeof features, Item>({
      features,
      columns,
      data,
      defaultColumn: { header: 'custom header' },
    })

    expect(table_getDefaultColumnDef(table).header).toBe('custom header')
  })
})
