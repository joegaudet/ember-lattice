// LatticeList @lanes and @layout="cards": masonry lanes (each item goes to the shortest lane),
// and cards with lanes from the width and @minCardWidth.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, render, waitUntil } from '@ember/test-helpers'
import { LatticeList } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import { MessageCard, heightAt, makeMessages, messageId } from 'test-app/list/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const translateY = (el: Element) =>
  Number(/translateY\(([-\d.]+)px\)/.exec(el.getAttribute('style') ?? '')?.[1] ?? NaN)
const item = (n: number) => find(`.lt-list-item[data-item-id="m${n}"]`) as HTMLElement | null

/**
 * The lane and the top of each item, for items placed in the shortest lane by real height.
 * `edge` is what the theme adds to each item (its border).
 */
function masonry(count: number, lanes: number, edge: number) {
  const ends = Array.from({ length: lanes }, () => 0)
  return Array.from({ length: count }, (_, n) => {
    const lane = ends.indexOf(Math.min(...ends))
    const top = ends[lane]!
    ends[lane] = top + heightAt(n) + edge
    return { lane, top }
  })
}

module('List | lanes', function (hooks) {
  setupRenderingTest(hooks)

  test('@lanes: masonry, each item goes to the shortest lane', async function (assert) {
    const items = makeMessages(60)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Photos"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @lanes={{3}}
          as |message|
        >
          <MessageCard @message={{message}} />
        </LatticeList>
      </template>,
    )
    await waitUntil(() => item(0) !== null && item(11) !== null)
    const expected = masonry(12, 3, item(0)!.offsetHeight - heightAt(0))
    await waitUntil(() => {
      const last = item(11)
      return last !== null && translateY(last) === expected[11]!.top
    })
    for (const [n, { lane, top }] of expected.entries()) {
      const el = item(n)!
      assert.dom(el).hasAttribute('data-lane', String(lane), `m${n} is in lane ${lane}`)
      assert.strictEqual(translateY(el), top, `m${n} starts at ${top} px`)
    }
    const root = find('.lt-list-sizer') as HTMLElement
    assert.strictEqual(item(0)!.offsetWidth, Math.floor(root.offsetWidth / 3), 'a lane is a third')
    assert.strictEqual(item(1)!.offsetLeft, item(0)!.offsetWidth, 'lane 1 starts after lane 0')
    assert.dom('.lt-list').hasAttribute('data-lt-layout', 'rows')
    await a11yAuditChecked()
  })

  test('@layout="cards": the lanes come from the width, and change on resize', async function (assert) {
    const items = makeMessages(60)
    await render(
      <template>
        <ListStyles />
        <div id="host" style="inline-size: 600px">
          <LatticeList
            @items={{items}}
            @label="Cards"
            @getItemId={{messageId}}
            @estimateSize={{50}}
            @layout="cards"
            @minCardWidth={{180}}
            as |message|
          >
            <MessageCard @message={{message}} />
          </LatticeList>
        </div>
      </template>,
    )
    assert.dom('.lt-list').hasAttribute('data-lt-layout', 'cards')
    await waitUntil(() => item(2)?.getAttribute('data-lane') === '2')
    assert.strictEqual(
      new Set(findAll('.lt-list-item').map(el => el.getAttribute('data-lane'))).size,
      3,
      '600 px with cards of 180 px or more: 3 lanes',
    )
    ;(find('.lt-list-root') as HTMLElement).style.inlineSize = '400px'
    await waitUntil(() =>
      findAll('.lt-list-item').every(el => ['0', '1'].includes(el.getAttribute('data-lane') ?? '')),
    )
    // The lanes share the scrollport: a classic vertical scrollbar takes its width from the 400 px.
    const scroller = find('.lt-list-scroller') as HTMLElement
    assert.strictEqual(scroller.offsetWidth, 400, 'the scroller is 400 px')
    assert.true(
      Math.abs(item(0)!.offsetWidth - scroller.clientWidth / 2) <= 0.5,
      `400 px: 2 lanes of half the scrollport (${item(0)!.offsetWidth} vs ${scroller.clientWidth / 2})`,
    )
    await a11yAuditChecked()
  })
})
