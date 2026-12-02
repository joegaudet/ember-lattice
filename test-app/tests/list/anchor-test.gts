// LatticeList @anchor="end" (chat): it starts at the bottom and stays at the bottom when new
// items arrive, unless the user has scrolled up. A prepend keeps the view still.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, render, scrollTo, settled, waitUntil } from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { LatticeList } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import { MessageCard, makeMessages, messageId } from 'test-app/list/fixtures'
import type { Message } from 'test-app/list/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

class Chat {
  @tracked items: Message[]
  previousCalls = 0
  constructor(items: Message[]) {
    this.items = items
  }
  append(count: number) {
    const last = this.items.at(-1)?.n ?? -1
    this.items = [...this.items, ...makeMessages(count, last + 1)]
  }
  prepend(count: number) {
    const first = this.items[0]?.n ?? 0
    this.items = [...makeMessages(count, first - count), ...this.items]
  }
  previous = () => {
    this.previousCalls++
    return Promise.resolve()
  }
}

const scroller = () => find('.lt-list-scroller') as HTMLElement
const atBottom = () => {
  const el = scroller()
  return el.scrollHeight - el.clientHeight - el.scrollTop < 2
}
const frame = () => new Promise(resolve => requestAnimationFrame(resolve))
const settle = async () => {
  for (let i = 0; i < 4; i++) await frame()
  await settled()
}
/** The top of an item, from the top of the scroller viewport. */
const topOf = (id: string) => {
  const item = find(`.lt-list-item[data-item-id="${id}"]`) as HTMLElement
  return item.getBoundingClientRect().top - scroller().getBoundingClientRect().top
}

module('List | anchor end', function (hooks) {
  setupRenderingTest(hooks)

  test('starts at the bottom, and does not load previous items before it gets there', async function (assert) {
    const chat = new Chat(makeMessages(100))
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{chat.items}}
          @label="Chat"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @anchor="end"
          @onLoadPrevious={{chat.previous}}
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </template>,
    )
    await waitUntil(atBottom)
    await settle()
    assert.true(atBottom(), 'at the bottom')
    assert.dom('.lt-list-item[data-item-id="m99"]').exists()
    assert.dom('.lt-list-item[data-item-id="m0"]').doesNotExist()
    assert.strictEqual(chat.previousCalls, 0, 'no load of previous items at the start')
    await a11yAuditChecked()
  })

  test('stays at the bottom when items arrive', async function (assert) {
    const chat = new Chat(makeMessages(30))
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{chat.items}}
          @label="Chat"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @anchor="end"
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </template>,
    )
    await waitUntil(atBottom)
    await settle()
    chat.append(3)
    await settle()
    await waitUntil(atBottom)
    assert.dom('.lt-list-item[data-item-id="m32"]').exists('the new item shows')
    assert.true(atBottom(), 'still at the bottom')
    await a11yAuditChecked()
  })

  test('does not move a user who has scrolled up', async function (assert) {
    const chat = new Chat(makeMessages(60))
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{chat.items}}
          @label="Chat"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @anchor="end"
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </template>,
    )
    await waitUntil(atBottom)
    await settle()
    await scrollTo(scroller(), 0, scroller().scrollTop - 600)
    await settle()
    const id = find('.lt-list-item:not([data-held])')?.getAttribute('data-item-id') ?? ''
    const before = topOf(id)
    chat.append(5)
    await settle()
    assert.false(atBottom(), 'not at the bottom')
    assert.true(Math.abs(topOf(id) - before) < 1, `${id} stays still`)

    chat.prepend(10)
    await settle()
    assert.true(Math.abs(topOf(id) - before) < 1, `${id} stays still after a prepend`)
    await a11yAuditChecked()
  })
})
