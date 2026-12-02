// Typed columns for the typed editor story: small stand-ins of the `@ember-lattice/column-types`
// shape (number, enum, boolean and date), as `tests/editing/typed-editor-test.gts` has.
import { constructTable } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import type { GridRow } from '@ember-lattice/ember'
import is from '@sindresorhus/is'
import { editFeatures } from 'test-app/editing/fixtures'

export interface Status {
  value: string
  label: string
}
const OPEN: Status = { value: 'open', label: 'Open' }
const HELD: Status = { value: 'held', label: 'On hold' }

export interface Task {
  id: string
  qty: number
  status: Status
  done: boolean
  due: Date
}

const numberType = {
  name: 'number',
  format: (v: unknown) => String(v ?? ''),
  parse: (text: string) => {
    const plain = text.replaceAll(',', '').trim()
    return /^-?\d+$/.test(plain) ? Number(plain) : undefined
  },
}
const enumType = {
  name: 'enum',
  format: (v: unknown) => (is.plainObject(v) && is.string(v['label']) ? v['label'] : ''),
  values: () => [OPEN, HELD],
}
const booleanType = { name: 'boolean', format: (v: unknown) => (v === true ? 'Yes' : 'No') }
const iso = (v: unknown) => (is.date(v) ? v.toISOString().slice(0, 10) : '')
const dateType = { name: 'date', format: iso, plain: iso }

const columns: Array<ColumnDef<typeof editFeatures, Task>> = [
  {
    id: 'qty',
    header: 'Qty',
    accessorKey: 'qty',
    meta: { columnType: numberType, lattice: { editable: true } },
  },
  {
    id: 'status',
    header: 'Status',
    accessorKey: 'status',
    meta: { columnType: enumType, lattice: { editable: true } },
  },
  {
    id: 'done',
    header: 'Done',
    accessorKey: 'done',
    meta: { columnType: booleanType, lattice: { editable: true } },
  },
  {
    id: 'due',
    header: 'Due',
    accessorKey: 'due',
    meta: { columnType: dateType, lattice: { editable: true } },
  },
]

/** A table of two tasks; `onCellEdit` writes the value into the data. */
export function makeTaskTable() {
  let data: Task[] = [
    { id: 't0', qty: 10, status: HELD, done: true, due: new Date('2026-03-04') },
    { id: 't1', qty: 25, status: OPEN, done: false, due: new Date('2026-04-01') },
  ]
  const table = constructTable({ features: editFeatures, columns, data, getRowId: t => t.id })
  const onCellEdit = (row: GridRow, columnId: string, value: unknown) => {
    data = data.map(t => (t.id === row.id ? { ...t, [columnId]: value } : t))
    table.setOptions(old => ({ ...old, data }))
    return Promise.resolve()
  }
  return { table, onCellEdit }
}
