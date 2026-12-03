// The Marquetry catalog entry of `@ember-lattice/marquetry`: a model streams a spec, and the
// Marquetry renderer shows it as a LatticeGrid.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, render, settled } from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { Render } from '@ember-marquetry/ember'
import type { Spec } from '@ember-marquetry/core'
import { latticeCatalog, latticeRegistry } from '@ember-lattice/marquetry'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const spec = (rows: Array<Record<string, string | number>>): Spec => ({
  root: 'grid',
  elements: {
    grid: {
      type: 'LatticeGrid',
      props: {
        label: 'Invoices',
        columns: [
          { key: 'id', label: 'Invoice' },
          { key: 'amount', label: 'Amount', align: 'end', sortable: true },
        ],
        rows,
        rowKey: 'id',
      },
    },
  },
  state: {},
})

module('Marquetry | LatticeGrid', function (hooks) {
  setupRenderingTest(hooks)

  test('the catalog accepts a grid spec and rejects one with no columns', function (assert) {
    assert.deepEqual(latticeCatalog.validate(spec([{ id: 'a', amount: 1 }])), [])
    const bad = spec([])
    const grid = bad.elements['grid']!
    bad.elements['grid'] = { ...grid, props: { ...grid.props, columns: [] } }
    assert.deepEqual(
      latticeCatalog.validate(bad).map(issue => [issue.elementId, issue.path.join('.')]),
      [['grid', 'columns']],
      'an empty column list is an error',
    )
  })

  test('a spec renders as a sortable grid with the rows of the spec', async function (assert) {
    const rows = [
      { id: 'inv-1', amount: 30 },
      { id: 'inv-2', amount: 10 },
      { id: 'inv-3', amount: 20 },
    ]
    const doc = spec(rows)
    await render(
      <template>
        <Render @spec={{doc}} @catalog={{latticeCatalog}} @registry={{latticeRegistry}} />
      </template>,
    )
    assert.dom('[role="grid"]').hasAria('label', 'Invoices')
    assert.dom('[role="columnheader"]').exists({ count: 2 })
    assert.dom('.lt-body .lt-row[data-row-id="inv-1"]').exists()
    const amounts = () =>
      [...document.querySelectorAll('.lt-body .lt-row [data-column-id="amount"]')].map(cell =>
        cell.textContent?.trim(),
      )
    assert.deepEqual(amounts(), ['30', '10', '20'])
    // A number column sorts descending first, as in TanStack Table.
    await click('.lt-header-cell[data-column-id="amount"]')
    assert.dom('.lt-header-cell[data-column-id="amount"]').hasAria('sort', 'descending')
    assert.deepEqual(amounts(), ['30', '20', '10'], 'a click on the header sorts the column')
    await click('.lt-header-cell[data-column-id="amount"]')
    assert.deepEqual(amounts(), ['10', '20', '30'], 'a second click sorts it ascending')
    await a11yAuditChecked()
  })

  test('the sort stays when the model streams more rows', async function (assert) {
    class Stream {
      @tracked spec = spec([
        { id: 'inv-1', amount: 30 },
        { id: 'inv-2', amount: 10 },
      ])
    }
    const stream = new Stream()
    await render(
      <template>
        <Render @spec={{stream.spec}} @catalog={{latticeCatalog}} @registry={{latticeRegistry}} />
      </template>,
    )
    const header = '.lt-header-cell[data-column-id="amount"]'
    await click(header)
    assert.dom(header).hasAria('sort', 'descending')

    stream.spec = spec([
      { id: 'inv-1', amount: 30 },
      { id: 'inv-2', amount: 10 },
      { id: 'inv-3', amount: 50 },
      { id: 'inv-4', amount: 20 },
    ])
    await settled()
    assert.dom(header).hasAria('sort', 'descending', 'the sort is the same')
    const amounts = [...document.querySelectorAll('.lt-body .lt-row [data-column-id="amount"]')]
    assert.deepEqual(
      amounts.map(cell => cell.textContent?.trim()),
      ['50', '30', '20', '10'],
      'the new rows are in the sorted order',
    )
    await a11yAuditChecked()
  })
})
