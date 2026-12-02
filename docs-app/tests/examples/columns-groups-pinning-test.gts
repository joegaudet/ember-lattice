import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import GroupsPinning from 'docs-app/examples/columns-groups-pinning'

const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`

module('Example | columns-groups-pinning', function (hooks) {
  setupRenderingTest(hooks)

  test('a group header row, and pinned columns at both ends', async function (assert) {
    await render(<template><GroupsPinning /></template>)
    assert.dom('.lt-header-row').exists({ count: 2 }, 'the group row and the leaf row')
    assert.dom('.lt-group-header').exists()
    assert.dom(header('id')).hasAttribute('data-pinned', 'start')
    assert.dom(header('total')).hasAttribute('data-pinned', 'end')
    assert.dom(header('customer')).doesNotHaveAttribute('data-pinned')
    await a11yAudit()
  })

  test('the separator resizes a column by 10 px with the arrow keys', async function (assert) {
    await render(<template><GroupsPinning /></template>)
    const handle = `${header('customer')} .lt-resize-handle`
    assert.dom(handle).hasAttribute('role', 'separator')
    assert.dom(handle).hasAria('valuenow', '180')
    await focus(handle)
    await triggerKeyEvent(handle, 'keydown', 'ArrowRight')
    assert.dom(handle).hasAria('valuenow', '190')
    assert.dom(header('customer')).hasStyle({ width: '190px' })
    await a11yAudit()
  })
})
