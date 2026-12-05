// Typed columns for the typed editor story: small stand-ins of the `@ember-lattice/column-types`
// shape (number, enum, boolean and date), as `tests/editing/typed-editor-test.gts` has. The story
// gives each type to `@type` of a `<g.Column>`.
import { tracked } from '@glimmer/tracking'
import type { GridRow } from '@ember-lattice/ember'
import is from '@sindresorhus/is'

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

export const numberType = {
  name: 'number',
  format: (v: unknown) => String(v ?? ''),
  parse: (text: string) => {
    const plain = text.replaceAll(',', '').trim()
    return /^-?\d+$/.test(plain) ? Number(plain) : undefined
  },
}
export const enumType = {
  name: 'enum',
  format: (v: unknown) => (is.plainObject(v) && is.string(v['label']) ? v['label'] : ''),
  values: () => [OPEN, HELD],
}
export const booleanType = { name: 'boolean', format: (v: unknown) => (v === true ? 'Yes' : 'No') }
const iso = (v: unknown) => (is.date(v) ? v.toISOString().slice(0, 10) : '')
export const dateType = { name: 'date', format: iso, plain: iso }

/** The ID of a task, for `@getRowId`. */
export const taskId = (task: Task) => task.id

/** Two tasks, for `@data`. `onCellEdit` writes the value into a new list. */
export class Tasks {
  @tracked rows: Task[] = [
    { id: 't0', qty: 10, status: HELD, done: true, due: new Date('2026-03-04') },
    { id: 't1', qty: 25, status: OPEN, done: false, due: new Date('2026-04-01') },
  ]

  onCellEdit = (row: GridRow, columnId: string, value: unknown) => {
    this.rows = this.rows.map(t => (t.id === row.id ? { ...t, [columnId]: value } : t))
    return Promise.resolve()
  }
}
