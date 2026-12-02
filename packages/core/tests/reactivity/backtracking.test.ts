import { describe, expect, it } from 'vitest'
import { beginTrackFrame, endTrackFrame } from '@glimmer/validator'
import { constructTable } from '../../src/core/table/constructTable.ts'
import { emberReactivityBindings } from '../../src/store-reactivity-bindings.ts'
import { rowSortingFeature } from '../../src/features/row-sorting/rowSortingFeature.ts'
import { createSortedRowModel } from '../../src/features/row-sorting/createSortedRowModel.ts'
import { sortFn_basic } from '../../src/features/row-sorting/sortFns.ts'
import { tableFeatures } from '../../src/helpers/tableFeatures.ts'
import type { ColumnDef } from '../../src/index.ts'

// A Glimmer render reads state inside an autotracking frame. A write to a tag that the
// same frame already read is a "backtracking" error in a development build. These tests
// read engine state the way a render does, and write state from an event after the frame.
type Person = { name: string; age: number }

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

const columns: Array<ColumnDef<typeof features, Person>> = [
  { accessorKey: 'name', id: 'name' },
  { accessorKey: 'age', id: 'age', sortFn: 'basic' },
]

const data: Array<Person> = [
  { name: 'b', age: 2 },
  { name: 'a', age: 1 },
]

function makeTable() {
  return constructTable({
    features,
    columns,
    data,
  })
}

/** Reads the table the way a template does: sorting state, then the rows. */
function render(table: ReturnType<typeof makeTable>) {
  beginTrackFrame()
  try {
    return {
      sorting: table.atoms.sorting.get(),
      ids: table.getRowModel().rows.map(row => row.original.name),
    }
  } finally {
    endTrackFrame()
  }
}

describe('backtracking: no write during a render read', () => {
  it('the harness detects a write to state that the frame already read', () => {
    const table = makeTable()
    beginTrackFrame()
    try {
      table.atoms.sorting.get()
      // Headless, no Ember app sets the Glimmer global context, so the backtracking check
      // finds the consumed tag but has no `assert` function to call. In an app, the
      // message is "You attempted to update ...". Both errors come from the same check.
      expect(() => table.setSorting([{ id: 'age', desc: false }])).toThrow(
        /You attempted to update|assert is not a function/,
      )
    } finally {
      endTrackFrame()
    }
  })

  it('a render read writes no state, and an event write after the render is allowed', () => {
    const table = makeTable()

    const first = render(table)
    expect(first.ids).toEqual(['b', 'a'])

    // The event handler runs outside the render frame.
    table.setSorting([{ id: 'age', desc: false }])

    const second = render(table)
    expect(second.sorting).toEqual([{ id: 'age', desc: false }])
    expect(second.ids).toEqual(['a', 'b'])
  })
})
