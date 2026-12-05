// LatticeGrid: the locale text (ADR 0024). The owner settings and the `@localeText` arg replace
// an aria-label and the live-region text, and the owner locale reaches the column type format.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, render, waitUntil } from '@ember/test-helpers'
import { constructTable, setLatticeLocale } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows, features } from 'test-app/grid/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`
const handle = (id: string) => `${header(id)} .lt-resize-handle`

module('Grid | locale', function (hooks) {
  setupRenderingTest(hooks)

  test('the owner text replaces an aria-label, the sort announcement and the row count', async function (assert) {
    setLatticeLocale(this.owner, {
      locale: 'de-DE',
      text: {
        'grid.resizeColumn': '{column} anpassen',
        'grid.sortedDescending': 'Sortiert nach {column}, absteigend',
        'grid.rowCount.other': '{count} Zeilen',
      },
    })
    const data = demoRows(1200)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom(handle('c1')).hasAria('label', 'Column 1 anpassen')
    assert.dom('[data-live="count"]').hasText('1.200 Zeilen', 'the count is in the locale')
    await click(header('c0'))
    assert.dom('[data-live="message"]').hasText('Sortiert nach Column 0, absteigend')
    await a11yAuditChecked()
  })

  test('the live regions have names from the locale text', async function (assert) {
    setLatticeLocale(this.owner, {
      text: { 'grid.messages': 'Tabellenmeldungen', 'grid.status': 'Tabellenstatus' },
    })
    const data = demoRows(0)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid-root > .lt-live').hasAria('label', 'Tabellenmeldungen')
    assert.dom('.lt-overlay-message').hasText('No rows').hasAria('label', 'Tabellenstatus')
    await a11yAuditChecked()
  })

  test('the @localeText arg replaces the owner text, and an RTL grid keeps its direction', async function (assert) {
    setLatticeLocale(this.owner, { text: { 'grid.resizeColumn': 'Owner {column}' } })
    const data = demoRows(3)
    const text = {
      'grid.resizeColumn': 'Local {column}',
      'grid.sortedDescending': 'Local sort: {column}',
    }
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @getRowId={{demoRowId}}
          @label="Orders"
          @rowHeight={{32}}
          @localeText={{text}}
          dir="rtl"
          as |g|
        >
          <DemoColumns @g={{g}} @count={{2}} />
        </LatticeGrid>
      </template>,
    )
    assert.dom(handle('c1')).hasAria('label', 'Local Column 1')
    await click(header('c0'))
    assert.dom('[data-live="message"]').hasText('Local sort: Column 0')
    await waitUntil(() => find('.lt-grid-root')?.getAttribute('dir'))
    assert.dom('.lt-grid-root').hasAttribute('dir', 'rtl')
    await a11yAuditChecked()
  })

  test('the owner locale goes to the column type format', async function (assert) {
    setLatticeLocale(this.owner, { locale: 'de-DE' })
    const numberType = {
      name: 'number',
      format: (v: unknown, locale?: string) => new Intl.NumberFormat(locale).format(Number(v)),
      parse: (text: string) => Number(text),
    }
    const columns: Array<ColumnDef<typeof features, { qty: number }>> = [
      { id: 'qty', header: 'Qty', accessorKey: 'qty', meta: { columnType: numberType } },
    ]
    const table = constructTable({ features, columns, data: [{ qty: 1500.5 }] })
    await render(
      <template><LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} /></template>,
    )
    assert.dom('.lt-body [data-column-id="qty"]').hasText('1.500,5')
    await a11yAuditChecked()
  })
})
