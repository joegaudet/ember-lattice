// The filters panel on typed columns: a BigInt filter, and the defaults of `meta.columnType`
// (the ops list, the parse of the input, the set filter of an enum). The test app does not
// depend on `@ember-lattice/column-types`, so the types here are small stand-ins of its shape.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { constructTable } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { FloatingFilter, SideBar } from '@ember-lattice/ui'
import { FloatingFilterHarness, SideBarHarness } from '@ember-lattice/test-support'
import ListStyles from 'test-app/list/list-styles'
import { features } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

interface Status {
  value: string
  label: string
}
const OPEN: Status = { value: 'open', label: 'Open' }
const HELD: Status = { value: 'held', label: 'On hold' }

interface Entry {
  id: number
  serial: bigint
  qty: number
  status: Status
}

const BIG = 2n ** 63n

const entries: Entry[] = Array.from({ length: 6 }, (_, i) => ({
  id: i,
  serial: BIG + BigInt(i),
  qty: i * 1000,
  status: i % 2 ? HELD : OPEN,
}))

/** The shape of the `@ember-lattice/column-types` number type: `1,500` reads as 1500. */
const numberType = {
  name: 'number',
  filterOps: ['gt', 'lt', 'between', 'in', 'blank'],
  format: (v: unknown) => String(v ?? ''),
  parse: (text: string) => {
    const plain = text.replaceAll(',', '').trim()
    return /^-?\d+(\.\d+)?$/.test(plain) ? Number(plain) : undefined
  },
}

const enumType = {
  name: 'enum',
  filterOps: ['in', 'notIn', 'blank', 'notBlank'],
  format: (v: unknown) => (v as Status | undefined)?.label ?? '',
  parse: (text: string) => [OPEN, HELD].find(s => s.label === text || s.value === text),
}

function makeLedger() {
  const columns: Array<ColumnDef<typeof features, Entry>> = [
    {
      id: 'serial',
      header: 'Serial',
      accessorKey: 'serial',
      filterFn: 'node',
      meta: { latticeUi: { filter: 'bigint' } },
    },
    {
      id: 'qty',
      header: 'Qty',
      accessorKey: 'qty',
      filterFn: 'node',
      meta: { columnType: numberType },
    },
    {
      id: 'status',
      header: 'Status',
      accessorKey: 'status',
      filterFn: 'node',
      meta: { columnType: enumType },
    },
  ]
  return constructTable({
    features,
    columns,
    data: entries,
    getRowId: (e: Entry) => `e${e.id}`,
  })
}

type Ledger = ReturnType<typeof makeLedger>
const ids = (table: Ledger) => table.getRowModel().rows.map(r => r.id)
const filters = () => new SideBarHarness(ember()).filters()

module('UI | typed filters', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the BigInt filter: number ops, exact past the safe integers, bad text does not filter', async function (assert) {
    const table = makeLedger()
    await render(
      <template>
        <ListStyles />
        <SideBar @table={{table}} @defaultPanel="filters" />
      </template>,
    )
    const serial = filters().conditionFilter('Serial')
    assert.strictEqual(await serial.inputType(), 'text')
    assert.strictEqual(await serial.inputMode(), 'numeric')
    assert.deepEqual(await serial.ops(), [
      'eq',
      'ne',
      'lt',
      'lte',
      'gt',
      'gte',
      'between',
      'blank',
      'notBlank',
    ])
    await serial.chooseOp('gt')
    await serial.enter(`${BIG + 3n}`)
    assert.deepEqual(table.getColumn('serial')!.getFilterValue(), {
      column: 'serial',
      op: 'gt',
      value: '9223372036854775811',
    })
    assert.deepEqual(ids(table), ['e4', 'e5'], 'exact: a Number compare sees equal values')
    await serial.enter('1.5')
    assert.strictEqual(table.getColumn('serial')!.getFilterValue(), undefined, 'no filter')
    assert.true(await serial.isInvalid())
    await serial.chooseOp('between')
    await serial.enter(`${BIG + 1n}`)
    await serial.enterTo(`${BIG + 2n}`)
    assert.deepEqual(ids(table), ['e1', 'e2'])
    await a11yAuditChecked()
  })

  test('meta.columnType gives the ops list, the parse of the input and the set filter', async function (assert) {
    const table = makeLedger()
    await render(
      <template>
        <ListStyles />
        <SideBar @table={{table}} @defaultPanel="filters" />
      </template>,
    )
    const qty = filters().conditionFilter('Qty')
    assert.deepEqual(
      await qty.opLabels(),
      ['Greater than', 'Less than', 'Between', 'Blank'],
      'the type ops, with no list ops',
    )
    assert.strictEqual(await qty.inputType(), 'text', 'locale text, not a number input')
    await qty.enter('2,500')
    assert.deepEqual(table.getColumn('qty')!.getFilterValue(), {
      column: 'qty',
      op: 'gt',
      value: 2500,
    })
    assert.deepEqual(ids(table), ['e3', 'e4', 'e5'])
    await qty.enter('lots')
    assert.strictEqual(table.getColumn('qty')!.getFilterValue(), undefined)
    assert.deepEqual(
      await filters().setFilter('Status').values(),
      ['On hold (3)', 'Open (3)'],
      'an enum gets the set filter, with the type labels',
    )
    await a11yAuditChecked()
  })
  test('the floating filter reads meta.columnType: the type parse and the BigInt kind', async function (assert) {
    const table = makeLedger()
    const qty = table.getColumn('qty')!
    const serial = table.getColumn('serial')!
    await render(
      <template>
        <FloatingFilter @column={{qty}} />
        <FloatingFilter @column={{serial}} />
      </template>,
    )
    await FloatingFilterHarness.named(ember(), 'Qty').enter('>= 2,500')
    assert.deepEqual(qty.getFilterValue(), { column: 'qty', op: 'gte', value: 2500 })
    assert.deepEqual(ids(table), ['e3', 'e4', 'e5'])
    await FloatingFilterHarness.named(ember(), 'Serial').enter(`< ${BIG + 1n}`)
    assert.deepEqual(serial.getFilterValue(), {
      column: 'serial',
      op: 'lt',
      value: '9223372036854775809',
    })
    assert.deepEqual(ids(table), [], 'qty >= 2500 and serial < 2^63 + 1 keep no row')
    await a11yAuditChecked()
  })
})
