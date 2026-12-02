// LatticeList @role="feed": the APG feed pattern. Each article is a tab stop, PageDown and
// PageUp move between articles, and an article is labelled by its title.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, focus, render, triggerKeyEvent, waitUntil } from '@ember/test-helpers'
import { LatticeList } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import { MessageArticle, makeMessages, messageId } from 'test-app/list/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const article = (id: string) => `.lt-list-item[data-item-id="${id}"]`

module('List | feed', function (hooks) {
  setupRenderingTest(hooks)

  test('articles are tab stops, labelled by their titles', async function (assert) {
    const items = makeMessages(100)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="News"
          @role="feed"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageArticle @message={{item}} />
        </LatticeList>
      </template>,
    )
    assert.dom('.lt-list').hasAttribute('role', 'feed')
    const articles = findAll('.lt-list-item')
    assert.true(
      articles.every(
        a => a.getAttribute('role') === 'article' && a.getAttribute('tabindex') === '0',
      ),
      'each article is a tab stop',
    )
    const title = find(`${article('m2')} [data-lt-item-title]`)!
    assert.true(title.id.length > 0, 'the title gets an id')
    assert.dom(article('m2')).hasAria('labelledby', title.id).hasAria('posinset', '3')
    await a11yAuditChecked()
  })

  test('PageDown and PageUp move the focus between articles', async function (assert) {
    const items = makeMessages(100)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="News"
          @role="feed"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageArticle @message={{item}} />
        </LatticeList>
      </template>,
    )
    await focus(article('m0'))
    await triggerKeyEvent(article('m0'), 'keydown', 'PageDown')
    assert.dom(article('m1')).isFocused()
    await triggerKeyEvent(article('m1'), 'keydown', 'PageUp')
    assert.dom(article('m0')).isFocused()
    let id = 'm0'
    for (let i = 0; i < 30; i++) {
      await triggerKeyEvent(article(id), 'keydown', 'PageDown')
      id = `m${i + 1}`
      await waitUntil(() => document.activeElement === find(article(id)))
    }
    assert.dom(article('m30')).isFocused('PageDown reaches an article out of the first view')
    await a11yAuditChecked()
  })
})
