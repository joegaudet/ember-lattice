// LatticeList: the DOM, the ARIA and the measured heights of docs/prd/2026-12-01-m3-list-board-contract/index.html,
// section 1.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, focus, render, scrollTo, settled, waitUntil } from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { htmlSafe } from '@ember/template'
import { LatticeList } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import { MessageCard, heightAt, makeMessages, messageId } from 'test-app/list/fixtures'
import type { Message } from 'test-app/list/fixtures'
import { makeTable } from 'test-app/grid/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const translateY = (el: Element) =>
  Number(/translateY\(([-\d.]+)px\)/.exec(el.getAttribute('style') ?? '')?.[1] ?? NaN)

class Model {
  @tracked items: Message[] = makeMessages(50)
}

class Sizes {
  @tracked small = false
}

const nextFrame = () => new Promise(resolve => requestAnimationFrame(resolve))

module('List | render', function (hooks) {
  setupRenderingTest(hooks)

  test('renders a virtual list with the ARIA of a list', async function (assert) {
    const items = makeMessages(50)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </template>,
    )

    assert
      .dom('.lt-list')
      .hasAttribute('role', 'list')
      .hasAria('label', 'Messages')
      .hasAttribute('data-lt-layout', 'rows')
      .doesNotHaveAria('busy')
    assert.dom('.lt-list > .lt-list-scroller').doesNotHaveAttribute('tabindex')
    assert.dom('.lt-list-scroller > .lt-list-sizer').exists()

    const rendered = findAll('.lt-list-item')
    assert.true(rendered.length > 3 && rendered.length < 50, `${rendered.length} items render`)
    const first = find('.lt-list-item[data-item-id="m0"]')!
    assert
      .dom(first)
      .hasAttribute('role', 'listitem')
      .hasAria('posinset', '1')
      .hasAria('setsize', '50')
      .doesNotHaveAria('selected')
      .doesNotHaveAttribute('tabindex')
    assert.dom('.lt-list-item[data-item-id="m2"]').hasAria('posinset', '3')
    await a11yAuditChecked()
  })

  test('measures each item: the next item starts at the real end of the last', async function (assert) {
    const items = makeMessages(50)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </template>,
    )
    // The theme adds a border to each item, so the real height is the content height plus a
    // fixed edge. Each item must start where the item before it really ends.
    const element = (n: number) => find(`.lt-list-item[data-item-id="m${n}"]`) as HTMLElement
    const realEnd = (n: number) =>
      [...Array(n).keys()].reduce((sum, i) => sum + element(i).offsetHeight, 0)
    await waitUntil(() => {
      const item = find('.lt-list-item[data-item-id="m3"]')
      return item !== null && translateY(item) === realEnd(3)
    })
    const edge = element(0).offsetHeight - heightAt(0)
    for (const n of [0, 1, 2, 3]) {
      assert.strictEqual(translateY(element(n)), realEnd(n), `m${n} starts at ${realEnd(n)} px`)
      assert.strictEqual(element(n).offsetHeight, heightAt(n) + edge, `m${n} has its own height`)
    }
    const sizer = find('.lt-list-sizer') as HTMLElement
    assert.true(sizer.offsetHeight > 400, 'the sizer holds all items')
    await a11yAuditChecked()
  })

  test('lists the rows of a Lattice table with @table', async function (assert) {
    // The engine form: this test pins the @table arg of LatticeList, which takes an engine table.
    const table = makeTable({ rowCount: 30, colCount: 2 })
    await render(
      <template>
        <ListStyles />
        <LatticeList @table={{table}} @label="Rows" @estimateSize={{40}} as |row index|>
          <div style="block-size: 40px"><button type="button">Row
              {{row.id}}
              at
              {{index}}</button></div>
        </LatticeList>
      </template>,
    )
    assert.dom('.lt-list-item[data-item-id="r0"]').hasText('Row r0 at 0')
    assert.dom('.lt-list-item[data-item-id="r1"]').hasAria('setsize', '30').hasText('Row r1 at 1')
    await a11yAuditChecked()
  })

  test('an item keeps its element while it is in range (sticky)', async function (assert) {
    const items = makeMessages(200)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </template>,
    )
    const before = find('.lt-list-item[data-item-id="m5"]')
    await scrollTo('.lt-list-scroller', 0, 120)

    assert.strictEqual(find('.lt-list-item[data-item-id="m5"]'), before, 'the same element')
    await scrollTo('.lt-list-scroller', 0, 6000)
    await waitUntil(() => find('.lt-list-item[data-item-id="m5"]') === null)
    assert.dom('.lt-list-item[data-item-id="m5"]').doesNotExist('it goes when out of range')
    await a11yAuditChecked()
  })

  test('an item with the focus is held; it is released when the focus leaves', async function (assert) {
    const items = makeMessages(200)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
        <button type="button" id="outside">Outside</button>
      </template>,
    )
    await focus('.lt-list-item[data-item-id="m1"] button')
    await scrollTo('.lt-list-scroller', 0, 6000)
    assert.dom('.lt-list-item[data-item-id="m1"]').hasAttribute('data-held', '')
    assert.dom('.lt-list-item[data-item-id="m1"] button').isFocused()
    await focus('#outside')
    assert.dom('.lt-list-item[data-item-id="m1"]').doesNotExist('released')
    await a11yAuditChecked()
  })

  test('a focused control in an item keeps the focus when the item moves in the DOM', async function (assert) {
    const items = makeMessages(200)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </template>,
    )
    await scrollTo('.lt-list-scroller', 0, 6000)
    const id = findAll('.lt-list-item').at(-1)?.getAttribute('data-item-id') ?? ''
    const button = find(`.lt-list-item[data-item-id="${id}"] button`) as HTMLElement
    await focus(button)
    await scrollTo('.lt-list-scroller', 0, 0)
    assert.dom(`.lt-list-item[data-item-id="${id}"]`).hasAttribute('data-held', '')
    assert.dom(button).isFocused('the same button has the focus')
    await a11yAuditChecked()
  })

  test('changes to @items render with no write during render', async function (assert) {
    const errors: string[] = []
    const onError = (event: ErrorEvent) => errors.push(event.message)
    window.addEventListener('error', onError)
    try {
      const model = new Model()
      await render(
        <template>
          <ListStyles />
          <LatticeList
            @items={{model.items}}
            @label="Messages"
            @getItemId={{messageId}}
            @estimateSize={{50}}
            as |item|
          >
            <MessageCard @message={{item}} />
          </LatticeList>
        </template>,
      )
      model.items = [...model.items, ...makeMessages(5, 50)]
      await settled()
      assert.dom('.lt-list-item').exists()
      assert.dom('.lt-list-item[data-item-id="m0"]').hasAria('setsize', '55')
      model.items = [...makeMessages(5, -5), ...model.items]
      await settled()
      model.items = model.items.slice(10)
      await settled()
      model.items = []
      await settled()
      assert.dom('.lt-list-item').doesNotExist('an empty list renders no items')
      model.items = makeMessages(3)
      await settled()
    } finally {
      window.removeEventListener('error', onError)
    }
    assert.false(
      errors.some(message => message.includes('You attempted to update')),
      'no backtracking error',
    )
    await a11yAuditChecked()
  })

  test('a resize that adds items to the range causes no ResizeObserver loop', async function (assert) {
    // The items shrink, so the ResizeObserver reports new sizes, the range grows and new items
    // mount. The list must not observe or resize items in the same ResizeObserver loop.
    const errors: string[] = []
    const onError = (event: ErrorEvent) => errors.push(event.message)
    window.addEventListener('error', onError)
    const sizes = new Sizes()
    const style = (small: boolean) => htmlSafe(`block-size: ${small ? 30 : 200}px`)
    const items = makeMessages(100)
    try {
      await render(
        <template>
          <ListStyles />
          <LatticeList
            @items={{items}}
            @label="Messages"
            @getItemId={{messageId}}
            @estimateSize={{200}}
            as |item|
          >
            <div style={{style sizes.small}}><button type="button">{{item.text}}</button></div>
          </LatticeList>
        </template>,
      )
      for (let i = 0; i < 5; i++) {
        sizes.small = !sizes.small
        await settled()
        for (let f = 0; f < 4; f++) await nextFrame()
      }
      await waitUntil(() => findAll('.lt-list-item').length > 4)
    } finally {
      window.removeEventListener('error', onError)
    }
    assert.deepEqual(
      errors.filter(message => message.includes('ResizeObserver')),
      [],
      'no ResizeObserver loop error',
    )
    await a11yAuditChecked()
  })
})
