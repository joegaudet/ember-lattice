// The locale text of the UI package (ADR 0024): the owner settings, the `@localeText` arg, and
// the locale that goes to the column type parse.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { constructTable, setLatticeLocale } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { FindBar, FindModel, FloatingFilter, StatusBar, Toolbar } from '@ember-lattice/ui'
import {
  FindBarHarness,
  FloatingFilterHarness,
  StatusBarHarness,
  ToolbarHarness,
} from '@ember-lattice/test-support'
import { LatticeGrid } from '@ember-lattice/ember'
import OrderColumns from 'test-app/ui/order-columns'
import { features, makeOrders, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

module('UI | locale', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the owner text replaces an aria-label, the status text and the find announcement', async function (assert) {
    setLatticeLocale(this.owner, {
      locale: 'de-DE',
      text: {
        'ui.toolbar.label': 'Rasterwerkzeuge',
        'ui.statusBar.total': 'Gesamt: {count}',
        'ui.find.count': '{position} von {count}',
        'ui.find.next': 'Nächster Treffer',
      },
    })
    // The engine form: FindModel takes the table when it is made, before a template-form grid.
    const table = makeOrders(1200)
    const model = new FindModel(table)
    await render(
      <template>
        <Toolbar @table={{table}} />
        <StatusBar @table={{table}} />
        <FindBar @model={{model}} />
      </template>,
    )
    assert.strictEqual(await new ToolbarHarness(ember()).label(), 'Rasterwerkzeuge')
    assert.strictEqual(
      await new StatusBarHarness(ember()).total(),
      'Gesamt: 1.200',
      'the count is in the locale',
    )
    const findBar = new FindBarHarness(ember())
    assert.strictEqual((await findBar.buttonNames())[1], 'Nächster Treffer')
    await findBar.find('Ada')
    assert.true(/^1 von \d/.test(await findBar.matchCount()))
    await a11yAuditChecked()
  })

  test('the @localeText arg replaces the owner text for one component', async function (assert) {
    setLatticeLocale(this.owner, { text: { 'ui.toolbar.label': 'Owner tools' } })
    const rows = orderRows(5)
    const text = { 'ui.toolbar.label': 'Local tools' }
    await render(
      <template>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @label="Orders"
          @rowHeight={{32}}
        >
          <:columns as |g|><OrderColumns @g={{g}} /></:columns>
          <:toolbar as |grid|>
            <Toolbar @table={{grid.table}} @localeText={{text}} />
            <Toolbar @table={{grid.table}} />
          </:toolbar>
        </LatticeGrid>
      </template>,
    )
    const toolbars = new ToolbarHarness(ember())
    assert.strictEqual(await toolbars.nth(0).label(), 'Local tools')
    assert.strictEqual(await toolbars.nth(1).label(), 'Owner tools')
    await a11yAuditChecked()
  })

  test('the owner locale goes to the column type parse of a filter', async function (assert) {
    setLatticeLocale(this.owner, { locale: 'de-DE' })
    // A stand-in of the column-types number type: it reads the separators of its locale.
    const numberType = {
      name: 'number',
      format: (v: unknown, locale?: string) => new Intl.NumberFormat(locale).format(Number(v)),
      parse: (text: string, locale?: string) => {
        const group = locale === 'de-DE' ? '.' : ','
        const plain = text.replaceAll(group, '').replace(',', '.').trim()
        return /^-?\d+(\.\d+)?$/.test(plain) ? Number(plain) : undefined
      },
    }
    const columns: Array<ColumnDef<typeof features, { qty: number }>> = [
      { id: 'qty', header: 'Qty', accessorKey: 'qty', meta: { columnType: numberType } },
    ]
    const table = constructTable({ features, columns, data: [{ qty: 1 }] })
    const column = table.getColumn('qty')!
    await render(<template><FloatingFilter @column={{column}} /></template>)
    await FloatingFilterHarness.named(ember(), 'Qty').enter('> 1.500')
    assert.deepEqual(column.getFilterValue(), { column: 'qty', op: 'gt', value: 1500 })
    await a11yAuditChecked()
  })

  test('a @locale arg goes to the column type parse, with no owner locale', async function (assert) {
    const numberType = {
      name: 'number',
      format: (v: unknown, locale?: string) => new Intl.NumberFormat(locale).format(Number(v)),
      parse: (text: string, locale?: string) => {
        const group = locale === 'de-DE' ? '.' : ','
        const plain = text.replaceAll(group, '').replace(',', '.').trim()
        return /^-?\d+(\.\d+)?$/.test(plain) ? Number(plain) : undefined
      },
    }
    const columns: Array<ColumnDef<typeof features, { qty: number }>> = [
      { id: 'qty', header: 'Qty', accessorKey: 'qty', meta: { columnType: numberType } },
    ]
    const table = constructTable({ features, columns, data: [{ qty: 1 }] })
    const column = table.getColumn('qty')!
    await render(<template><FloatingFilter @column={{column}} @locale="de-DE" /></template>)
    await FloatingFilterHarness.named(ember(), 'Qty').enter('> 1.500')
    assert.deepEqual(column.getFilterValue(), { column: 'qty', op: 'gt', value: 1500 })
    await a11yAuditChecked()
  })
})
