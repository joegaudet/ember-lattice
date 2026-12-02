import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { ember } from '@harnessed-ts/ember'
import { ListHarness } from '@ember-lattice/test-support'
import SurfacesList from 'docs-app/examples/surfaces-list'

module('Example | surfaces-list', function (hooks) {
  setupRenderingTest(hooks)

  test('a virtual list of cards, with the ARIA of a list', async function (assert) {
    await render(<template><SurfacesList /></template>)
    // `named` finds the list by its role and its accessible name.
    const list = ListHarness.named(ember(), 'Orders', 'list')
    await assert.harness(list).isPresent()
    assert.strictEqual(await list.self.attribute('data-lt-layout'), 'cards')
    const rendered = (await list.renderedItemIds()).length
    assert.true(rendered > 1 && rendered < 200, `${rendered} of 200 cards render`)
    assert.strictEqual(await list.itemCount(), 200)
    await assert.harness(list.item('1')).readsAs(/Ada Lovelace/)
    await a11yAuditChecked()
  })
})
