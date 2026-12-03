// The checked audit fails when axe can check no contrast, also with no violations.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeTable } from 'test-app/grid/fixtures'
import { a11yAuditChecked } from './a11y-audit-checked.ts'

module('Helpers | a11yAuditChecked', function (hooks) {
  setupRenderingTest(hooks)

  test('passes on a grid with the theme, and fails when an element covers the cells', async function (assert) {
    const table = makeTable({ rowCount: 5, colCount: 3 })
    await render(
      <template><LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} /></template>,
    )
    await a11yAuditChecked()
    assert.ok(true, 'the grid passes')

    const cover = document.createElement('div')
    cover.setAttribute('style', 'position: fixed; inset: 0; background: white; z-index: 10')
    document.querySelector('#ember-testing')!.append(cover)
    await assert.rejects(a11yAuditChecked(), /checked no node for color-contrast/)
  })
})
