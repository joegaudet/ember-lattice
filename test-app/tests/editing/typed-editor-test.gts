// Editing: the default editor and parse of a typed column (`meta.columnType`). The test app does
// not depend on `@ember-lattice/column-types`, so the types here are small stand-ins of its shape.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { fillIn, find, findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { constructTable } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { editFeatures } from 'test-app/editing/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

interface Status {
  value: string
  label: string
}
const OPEN: Status = { value: 'open', label: 'Open' }
const HELD: Status = { value: 'held', label: 'On hold' }

interface Task {
  id: string
  qty: number
  status: Status
  done: boolean
  due: Date
  note: number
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
  format: (v: unknown) => (v as Status | undefined)?.label ?? '',
  values: () => [OPEN, HELD],
}
const booleanType = { name: 'boolean', format: (v: unknown) => (v ? 'Yes' : 'No') }
const dateType = {
  name: 'date',
  format: (v: unknown) => (v as Date).toISOString().slice(0, 10),
  plain: (v: unknown) => (v as Date).toISOString().slice(0, 10),
}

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
  // A typed column that is not editable: a type alone does not make a column editable.
  { id: 'note', header: 'Note', accessorKey: 'note', meta: { columnType: numberType } },
]

const cell = (column: string) => find(`.lt-body [data-column-id="${column}"]`)!
const control = () => find('.lt-overlay .lt-editor .fw-control') as HTMLInputElement | null
const key = (target: Element, k: string) => triggerKeyEvent(target, 'keydown', k)

module('Editing | typed editors', function (hooks) {
  setupRenderingTest(hooks)

  test('meta.columnType picks the editor and parses a typed key', async function (assert) {
    const data: Task[] = [
      { id: 't0', qty: 10, status: HELD, done: true, due: new Date('2026-03-04'), note: 1 },
    ]
    const table = constructTable({ features: editFeatures, columns, data, getRowId: t => t.id })
    const saved: unknown[] = []
    const editing = new EditController({
      onCellEdit: (_row, _column, value) => {
        saved.push(value)
        return Promise.resolve()
      },
    })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Tasks" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    await focus(cell('qty'))
    await key(cell('qty'), '7')
    assert.dom(control()!).hasAttribute('type', 'number', 'a number type: the number control')
    await key(control()!, 'Enter')
    assert.deepEqual(saved, [7], 'the typed key reads through the type parse')

    await focus(cell('status'))
    await key(cell('status'), 'Enter')
    assert.dom('.lt-overlay select.fw-control').exists('an enum type: a select')
    assert.deepEqual(
      findAll('.lt-overlay option').map(o => o.textContent?.trim()),
      ['', 'Open', 'On hold'],
      'the options are the type values, with the type labels',
    )
    await key(control()!, 'Escape')

    await focus(cell('done'))
    await key(cell('done'), 'Enter')
    assert.dom('.lt-overlay input[type="checkbox"]').isChecked('a boolean type: a checkbox')
    await key(control()!, 'Escape')

    await focus(cell('due'))
    await key(cell('due'), 'Enter')
    assert.dom(control()!).hasAttribute('type', 'date', 'a date type: the date control')
    assert.dom(control()!).hasValue('2026-03-04', 'a Date value shows as ISO date text')
    await a11yAuditChecked()
    await key(control()!, 'Escape')

    await focus(cell('note'))
    await key(cell('note'), 'Enter')
    assert.dom('.lt-overlay .lt-editor').doesNotExist('no editable: no edit')
  })
  test('a money type gets a text input with the plain text, and the input reads through the type', async function (assert) {
    interface Price {
      amount: string
      currency: string
    }
    interface Line {
      id: string
      price: Price
    }
    const moneyType = {
      name: 'money',
      format: (v: unknown) => `$${(v as Price).amount}`,
      plain: (v: unknown) => (v as Price).amount,
      parse: (text: string): Price | undefined =>
        /^\d+(\.\d+)?$/.test(text.trim()) ? { amount: text.trim(), currency: 'USD' } : undefined,
    }
    const lineColumns: Array<ColumnDef<typeof editFeatures, Line>> = [
      {
        id: 'price',
        header: 'Price',
        accessorKey: 'price',
        meta: { columnType: moneyType, lattice: { editable: true } },
      },
    ]
    const table = constructTable({
      features: editFeatures,
      columns: lineColumns,
      data: [{ id: 'l0', price: { amount: '12.50', currency: 'USD' } }],
      getRowId: l => l.id,
    })
    const saved: unknown[] = []
    const editing = new EditController({
      onCellEdit: (_row, _column, value) => {
        saved.push(value)
        return Promise.resolve()
      },
    })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Lines" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    await focus(cell('price'))
    await key(cell('price'), 'Enter')
    assert.dom(control()!).hasAttribute('type', 'text').hasValue('12.50', 'the plain text')
    await fillIn(control()!, '13.25')
    await key(control()!, 'Enter')
    assert.deepEqual(
      saved,
      [{ amount: '13.25', currency: 'USD' }],
      'the type parse makes the value',
    )
    await a11yAuditChecked()
  })
})
