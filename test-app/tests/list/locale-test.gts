// LatticeList: the locale text (ADR 0024). The list has one key, the loading status. The
// accessible name comes from `@label`, so the app gives it in its own language.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, scrollTo, settled, waitUntil } from '@ember/test-helpers'
import { setLatticeLocale } from '@ember-lattice/core'
import { LatticeList } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import { MessageCard, makeMessages, messageId } from 'test-app/list/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

/** A load that stays in progress until the test calls `done`. */
class Load {
  calls = 0
  done = () => {}
  more = () => {
    this.calls++
    return new Promise<void>(resolve => (this.done = resolve))
  }
}

module('List | locale', function (hooks) {
  setupRenderingTest(hooks)

  test('the owner text and the @localeText arg replace the loading status', async function (assert) {
    setLatticeLocale(this.owner, { text: { 'list.loading': 'Wird geladen…' } })
    const items = makeMessages(40)
    const owner = new Load()
    const local = new Load()
    const text = { 'list.loading': 'Chargement…' }
    await render(
      <template>
        <ListStyles />
        <div class="owner-list">
          <LatticeList
            @items={{items}}
            @label="Messages"
            @getItemId={{messageId}}
            @estimateSize={{50}}
            @onLoadMore={{owner.more}}
            as |item|
          >
            <MessageCard @message={{item}} />
          </LatticeList>
        </div>
        <div class="local-list">
          <LatticeList
            @items={{items}}
            @label="Other messages"
            @getItemId={{messageId}}
            @estimateSize={{50}}
            @onLoadMore={{local.more}}
            @localeText={{text}}
            as |item|
          >
            <MessageCard @message={{item}} />
          </LatticeList>
        </div>
      </template>,
    )
    await scrollTo('.owner-list .lt-list-scroller', 0, 100_000)
    await scrollTo('.local-list .lt-list-scroller', 0, 100_000)
    await waitUntil(() => owner.calls > 0 && local.calls > 0)
    await settled()
    assert.dom('.owner-list .lt-list-loading[role="status"]').hasText('Wird geladen…')
    assert.dom('.local-list .lt-list-loading[role="status"]').hasText('Chargement…')
    await a11yAuditChecked()
    owner.done()
    local.done()
    await settled()
  })
})
