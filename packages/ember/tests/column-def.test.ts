// The column def of a `<g.Column>` declaration (ADR 0028): each arg against the engine option
// that it gives. The render tests compare the DOM of the two forms
// (test-app/tests/grid/template-form-test.gts).
import { describe, expect, it } from 'vitest'
import {
  columnDefOf,
  duplicateIds,
  initialStateOf,
  missingFeatures,
  NO_BLOCKS,
} from '../src/grid/columns/column-def.ts'
import type { LatticeColumnArgs } from '../src/grid/columns/column-def.ts'

const base: LatticeColumnArgs = { id: 'total', label: 'Total' }
// The args of editing and ui come from their packages (declaration merging), so a loose type.
const def = (args: Partial<LatticeColumnArgs> & Record<string, unknown>) =>
  columnDefOf({ ...base, ...args } as LatticeColumnArgs, NO_BLOCKS)

describe('columnDefOf', () => {
  it('maps @id, @label and the default accessor', () => {
    expect(def({})).toEqual({
      id: 'total',
      header: 'Total',
      accessorKey: 'total',
      enableSorting: false,
      enableResizing: false,
    })
  })

  it('@field and @value give the accessor', () => {
    expect(def({ field: 'sum' }).accessorKey).toBe('sum')
    const value = (row: never) => row
    const withValue = def({ value, field: 'ignored' })
    expect(withValue.accessorFn).toBe(value)
    expect(withValue.accessorKey).toBeUndefined()
  })

  it('maps each option arg to its engine option', () => {
    const sortFn = () => 0
    const filterFn = () => true
    expect(
      def({
        size: 120,
        minSize: 40,
        maxSize: 400,
        flex: 2,
        sortable: true,
        sortFn,
        resizable: true,
        hideable: false,
        pinnable: false,
        filterFn,
        filterable: false,
        groupable: true,
        aggregate: 'sum',
      }),
    ).toEqual({
      id: 'total',
      header: 'Total',
      accessorKey: 'total',
      size: 120,
      minSize: 40,
      maxSize: 400,
      flex: 2,
      enableSorting: true,
      sortFn,
      enableResizing: true,
      enableHiding: false,
      enablePinning: false,
      filterFn,
      enableColumnFilter: false,
      enableGrouping: true,
      aggregationFn: 'sum',
    })
  })

  it('puts the cell options in meta.lattice', () => {
    const format = (v: unknown) => String(v)
    const tooltip = () => 'tip'
    const cellDescription = () => 'described'
    const cellInvalid = () => false
    expect(
      def({
        format,
        align: 'end',
        cellKind: 'cheap',
        tooltip,
        editMode: 'popup',
        editTrigger: 'singleClick',
        rowDrag: true,
        cellDescription,
        cellInvalid,
      }).meta,
    ).toEqual({
      lattice: {
        format,
        align: 'end',
        cellKind: 'cheap',
        tooltip,
        editMode: 'popup',
        editTrigger: 'singleClick',
        rowDrag: true,
        cellDescription,
        cellInvalid,
      },
    })
  })

  it('puts the editing options in meta.lattice', () => {
    const parse = (text: string) => Number(text)
    const search = () => Promise.resolve([])
    const schema = () => undefined
    expect(
      def({
        editor: 'input',
        editable: true,
        schema,
        parse,
        options: ['a', 'b'],
        search,
      }).meta,
    ).toEqual({
      lattice: { editor: 'input', editable: true, schema, parse, options: ['a', 'b'], search },
    })
  })

  it('puts the ui options in meta.latticeUi', () => {
    const onRename = () => undefined
    expect(def({ filter: 'number', onRename }).meta).toEqual({
      latticeUi: { filter: 'number', onRename },
    })
  })

  it('@type gives meta.columnType, and @meta and @columnDef add more', () => {
    const type = { name: 'money', format: (v: unknown) => String(v) }
    const result = columnDefOf(
      {
        ...base,
        type,
        meta: { other: 1 },
        columnDef: { enableMultiSort: false, meta: { lattice: { align: 'start' }, own: true } },
        align: 'end',
      },
      NO_BLOCKS,
    )
    expect(result['enableMultiSort']).toBe(false)
    expect(result.meta).toEqual({
      own: true,
      other: 1,
      columnType: type,
      lattice: { align: 'end' },
    })
  })

  it('the blocks set the block flags', () => {
    const result = columnDefOf(base, { cell: true, header: true, headerEnd: true, editor: true })
    expect(result.meta?.lattice).toEqual({
      cellBlock: true,
      headerBlock: true,
      headerEndBlock: true,
      editorBlock: true,
    })
  })

  it('the component args go to meta.lattice', () => {
    const cell = {} as NonNullable<LatticeColumnArgs['cell']>
    const headerLabel = {} as NonNullable<LatticeColumnArgs['headerLabel']>
    const headerEnd = {} as NonNullable<LatticeColumnArgs['headerEnd']>
    expect(def({ cell, headerLabel, headerEnd }).meta).toEqual({
      lattice: { cell, headerLabel, header: headerEnd },
    })
  })
})

describe('initialStateOf', () => {
  it('gives the pinning and the visibility of @pinned and @hidden', () => {
    expect(
      initialStateOf([
        { id: 'a', label: 'A', pinned: 'start' },
        { id: 'b', label: 'B', hidden: true },
        { id: 'c', label: 'C', pinned: 'end' },
        { id: 'd', label: 'D' },
      ]),
    ).toEqual({
      columnPinning: { start: ['a'], end: ['c'] },
      columnVisibility: { b: false },
    })
    expect(initialStateOf([{ id: 'a', label: 'A' }])).toEqual({})
  })
})

describe('duplicateIds', () => {
  it('gives each ID that two declarations have', () => {
    expect(
      duplicateIds([
        { id: 'a', label: 'A' },
        { id: 'b', label: 'B' },
        { id: 'a', label: 'A2' },
      ]),
    ).toEqual(['a'])
  })
})

describe('missingFeatures', () => {
  const features = ['rowSortingFeature', 'columnPinningFeature', 'columnVisibilityFeature']

  it('names each arg whose feature the grid does not have', () => {
    expect(
      missingFeatures(
        [
          { id: 'a', label: 'A', sortable: true, groupable: true },
          { id: 'b', label: 'B', filterable: true, aggregate: 'sum' },
          { id: 'c', label: 'C', filterFn: 'includesString' },
        ],
        features,
      ),
    ).toEqual([
      { id: 'a', arg: 'groupable', feature: 'columnGroupingFeature' },
      { id: 'b', arg: 'filterable', feature: 'columnFilteringFeature' },
      { id: 'b', arg: 'aggregate', feature: 'rowAggregationFeature' },
      { id: 'c', arg: 'filterFn', feature: 'columnFilteringFeature' },
    ])
  })

  it('an arg that is false needs no feature', () => {
    expect(missingFeatures([{ id: 'a', label: 'A', groupable: false }], features)).toEqual([])
  })
})
