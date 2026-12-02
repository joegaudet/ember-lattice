import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, fillIn, render } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import SortFilter from 'docs-app/examples/rows-sort-filter'

const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`
const cell = (aria: number, id: string) =>
  `.lt-row[aria-rowindex="${aria}"] [data-column-id="${id}"]`

module('Example | rows-sort-filter', function (hooks) {
  setupRenderingTest(hooks)

  test('the first sort is by region, and Shift+click adds the total', async function (assert) {
    await render(<template><SortFilter /></template>)
    assert.dom(header('region')).hasAria('sort', 'ascending')
    assert.dom(cell(2, 'region')).hasText('East')

    await click(header('total'), { shiftKey: true })
    assert.dom(header('region')).hasAria('sort', 'ascending')
    assert.dom(header('total')).hasAria('sort', 'descending')
    await a11yAudit()
  })

  test('the filter keeps the rows whose customer contains the text', async function (assert) {
    await render(<template><SortFilter /></template>)
    assert.dom('[data-test-shown]').hasText('48 orders')
    await fillIn('#customer-filter', 'grace')
    assert.dom('[data-test-shown]').hasText('6 orders')
    assert.dom('.lt-grid').hasAria('rowcount', '7')
    assert.dom(cell(2, 'customer')).hasText('Grace Hopper')
    await a11yAudit()
  })
})
