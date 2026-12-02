import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, findAll, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import SurfacesGrid from 'docs-app/examples/surfaces-grid'

const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`

module('Example | surfaces-grid', function (hooks) {
  setupRenderingTest(hooks)

  test('1,000 rows, with only the rows in view in the DOM', async function (assert) {
    await render(<template><SurfacesGrid /></template>)
    assert.dom('.lt-grid').hasAria('rowcount', '1001').hasAria('colcount', '7')
    const rendered = findAll('.lt-body .lt-row').length
    assert.true(rendered > 3 && rendered < 60, `${rendered} rows in the DOM`)
    assert.dom(header('id')).hasAttribute('data-pinned', 'start')
    await a11yAudit()
  })

  test('a header click sorts, and Space selects the row', async function (assert) {
    await render(<template><SurfacesGrid /></template>)
    await click(header('total'))
    assert.dom(header('total')).hasAria('sort', 'descending')
    assert.dom('.lt-row[aria-rowindex="2"] [data-column-id="total"]').hasText('$519')

    const cell = '.lt-row[aria-rowindex="2"] [data-column-id="customer"]'
    await triggerKeyEvent(cell, 'keydown', ' ')
    assert.dom('.lt-row[aria-rowindex="2"]').hasAria('selected', 'true')
    await a11yAudit()
  })
})
