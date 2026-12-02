import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { fillIn, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import UiFilters from 'docs-app/examples/ui-filters'
import { makeOrders } from 'docs-app/examples/data/orders'

module('Example | ui-filters', function (hooks) {
  setupRenderingTest(hooks)

  test('the floating filter takes an op prefix, and the status bar counts', async function (assert) {
    await render(<template><UiFilters /></template>)
    assert.dom('.lt-status-bar [data-stat="total"]').hasText('Total: 48')
    const input = '.lt-floating-row [data-column-id="total"] input'
    assert.dom(input).hasAria('label', 'Filter Total')

    await fillIn(input, '>= 400')
    const expected = makeOrders().filter(order => order.total >= 400).length
    assert.dom('.lt-status-bar [data-stat="filtered"]').hasText(`Filtered: ${expected}`)
    await a11yAudit()
  })

  test('the quick filter searches every column', async function (assert) {
    await render(<template><UiFilters /></template>)
    await fillIn('input[aria-label="Search the orders"]', 'hopper')
    assert.dom('.lt-status-bar [data-stat="filtered"]').hasText('Filtered: 6')
    await a11yAudit()
  })

  test('the column menu opens from the header slot', async function (assert) {
    await render(<template><UiFilters /></template>)
    const trigger =
      '.lt-header-cell[data-column-id="region"] .lt-header-slot button[aria-label="Region column menu"]'
    assert.dom(trigger).hasAttribute('tabindex', '-1')
    await triggerKeyEvent(trigger, 'keydown', 'Enter')
    assert.dom('[role="menu"]').exists()
    await a11yAudit()
  })
})
