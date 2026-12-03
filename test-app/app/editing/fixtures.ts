// An editable table for the editing tests and the demo. The data is a list of plain objects. An
// edit replaces the list and gives it to the table, as an app does after a save.
import {
  cellSelectionFeature,
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import type { GridRow } from '@ember-lattice/ember'
import type { Validator } from '@ember-formwright/ember'
import is from '@sindresorhus/is'
import '@ember-lattice/editing'

export const editFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  cellSelectionFeature,
})

export interface Item {
  id: string
  name: string
  qty: number
  due: string
  status: string
  done: boolean
}

/** A Standard Schema with no library: the name must not be empty. */
export const required: Validator = {
  '~standard': {
    version: 1,
    vendor: 'test-app',
    validate: (value: unknown) =>
      is.string(value) && value.trim() !== ''
        ? { value }
        : { issues: [{ message: 'A name is required' }] },
  },
}

/** A Standard Schema: a number that is not NaN. */
export const aNumber: Validator = {
  '~standard': {
    version: 1,
    vendor: 'test-app',
    validate: (value: unknown) =>
      is.number(value) && !Number.isNaN(value)
        ? { value }
        : { issues: [{ message: 'A number is required' }] },
  },
}

export const STATUSES = ['open', 'held', 'closed'] as const

export const items = (count: number): Item[] =>
  Array.from({ length: count }, (_, i) => ({
    id: `i${i}`,
    name: `Item ${i}`,
    qty: (i + 1) * 10,
    due: `2026-01-${String(i + 1).padStart(2, '0')}`,
    status: STATUSES[i % 3]!,
    done: i % 2 === 0,
  }))

const columns: Array<ColumnDef<typeof editFeatures, Item>> = [
  {
    id: 'name',
    header: 'Name',
    accessorKey: 'name',
    meta: { lattice: { editor: 'input', schema: required } },
  },
  {
    id: 'qty',
    header: 'Qty',
    accessorKey: 'qty',
    meta: {
      lattice: {
        editor: 'number',
        schema: aNumber,
        parse: (text: string) => Number(text),
        align: 'end',
      },
    },
  },
  { id: 'due', header: 'Due', accessorKey: 'due', meta: { lattice: { editor: 'date' } } },
  {
    id: 'status',
    header: 'Status',
    accessorKey: 'status',
    meta: { lattice: { editor: 'select', options: STATUSES } },
  },
  { id: 'done', header: 'Done', accessorKey: 'done', meta: { lattice: { editor: 'checkbox' } } },
  { id: 'code', header: 'Code', accessorFn: (item: Item) => item.id.toUpperCase() },
]

type Trigger = 'singleClick' | 'doubleClick' | 'none'

/** The columns, with popup edit and an edit trigger for the given column IDs. */
const withOptions = (popup: readonly string[], trigger: Partial<Record<string, Trigger>>) =>
  columns.map(def => {
    const id = def.id ?? ''
    if (!popup.includes(id) && !trigger[id]) return def
    const lattice = { ...def.meta?.lattice }
    if (popup.includes(id)) lattice.editMode = 'popup'
    if (trigger[id]) lattice.editTrigger = trigger[id]
    return { ...def, meta: { lattice } }
  })

/** A table and its data. `onCellEdit` writes the value into the data. */
export function makeEditTable(
  count = 5,
  options: { popup?: readonly string[]; trigger?: Partial<Record<string, Trigger>> } = {},
) {
  let data = items(count)
  const table = constructTable({
    features: editFeatures,
    columns: withOptions(options.popup ?? [], options.trigger ?? {}),
    data,
    getRowId: (item: Item) => item.id,
    autoResetCellSelection: false,
  })
  const write = (rowId: string, columnId: string, value: unknown) => {
    data = data.map(item => (item.id === rowId ? { ...item, [columnId]: value } : item))
    table.setOptions(old => ({ ...old, data }))
  }
  const onCellEdit = (row: GridRow, columnId: string, value: unknown) => {
    write(row.id, columnId, value)
    return Promise.resolve()
  }
  return { table, write, onCellEdit, data: () => data }
}
