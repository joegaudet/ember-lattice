import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { click, find, render, waitUntil } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import StylesPresets from 'docs-app/examples/styles-presets'

const button = (name: string) =>
  [...document.querySelectorAll('button')].find(b => b.textContent?.trim() === name)!

module('Example | styles-presets', function (hooks) {
  setupRenderingTest(hooks)

  test('the density changes the row height; borders and zebra are attributes', async function (assert) {
    await render(<template><StylesPresets /></template>)
    assert
      .dom('.lt-grid')
      .hasAttribute('data-lt-density', 'normal')
      .hasAttribute('data-lt-borders', 'rows')
    assert.dom('.lt-row[aria-rowindex="3"]').hasStyle({ height: '32px' })

    await click(button('Compact'))
    assert.dom('.lt-grid').hasAttribute('data-lt-density', 'compact')
    await waitUntil(() =>
      find('.lt-row[aria-rowindex="3"]')?.getAttribute('style')?.includes('translateY(28px)'),
    )
    assert.dom('.lt-row[aria-rowindex="3"]').hasStyle({ height: '28px' })

    await click(button('Cells'))
    assert.dom('.lt-grid').hasAttribute('data-lt-borders', 'cells')
    await click('[data-test-zebra]')
    assert.dom('.lt-grid').hasAttribute('data-lt-zebra')
    await a11yAudit()
  })
})
