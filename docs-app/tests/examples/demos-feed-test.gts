import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { ListHarness } from '@ember-lattice/test-support'
import Feed from 'docs-app/examples/demos-feed'

/** The first and the last post that the feed holds, from its status badge. */
async function ends() {
  const text = await createQuery(ember(), [], testId('feed-status')).text()
  const [first = 0, last = 0] = (text.match(/\d+/g) ?? []).slice(1).map(Number)
  return { first, last }
}

module('Example | demos-feed', function (hooks) {
  setupRenderingTest(hooks)

  test('the feed opens in the middle and loads newer and older posts', async function (assert) {
    await render(<template><Feed @posts={{1000}} /></template>)
    const feed = ListHarness.named(ember(), 'Posts', 'feed')
    await feed.item('500').waitFor('visible', { timeout: 10000 })
    // At the top of the view, the feed loads the newer posts above the first one.
    await until(async () => (await ends()).first > 500, { message: 'newer posts' })
    assert.strictEqual((await ends()).last, 481, 'one page of older posts')

    // At the end of the view, it loads the older posts below the last one.
    await feed.scrollToEnd()
    await until(async () => (await ends()).last < 481, { message: 'older posts' })
    assert.true((await ends()).last <= 461)
    await a11yAuditChecked()
  })
})
