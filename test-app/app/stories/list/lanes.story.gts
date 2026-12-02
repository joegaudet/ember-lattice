// LatticeList with @lanes: a masonry layout. Each item goes to the lane that ends first, so
// items of different heights fill the lanes with no gaps.
import { LatticeList } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { until } from '../play.ts'
import Surface from '../surface.gts'
import { MessageCard, heightAt, makeMessages, messageId } from 'test-app/list/fixtures'
import ListStyles from 'test-app/list/list-styles'

const messages = makeMessages(200)

const translateY = (el: Element) =>
  Number(/translateY\(([-\d.]+)px\)/.exec(el.getAttribute('style') ?? '')?.[1] ?? NaN)

/** The lane of each item when each item goes to the lane that ends first. */
function masonry(count: number, lanes: number, edge: number) {
  const ends = Array.from({ length: lanes }, () => 0)
  return Array.from({ length: count }, (_, n) => {
    const lane = ends.indexOf(Math.min(...ends))
    const top = ends[lane]!
    ends[lane] = top + heightAt(n) + edge
    return { lane, top }
  })
}

export const story = {
  name: 'Lattice/List/Lanes',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Photos' },
    lanes: { type: 'number', label: 'Lanes', defaultValue: 3, min: 1, max: 6, step: 1 },
  }),
  play: async ({ element, step }: PlayContext) => {
    const lanes = story.props.lanes
    const item = (n: number) => element.querySelector<HTMLElement>(`[data-item-id="m${n}"]`)
    await step(
      `the first items fill ${lanes} lanes, each in the lane that ends first`,
      async () => {
        await until(() => item(11) !== null, 'twelve items')
        // The edge is what the theme adds to each item (its border).
        const expected = masonry(12, lanes, item(0)!.offsetHeight - heightAt(0))
        await until(
          () =>
            expected.every(({ lane, top }, n) => {
              const el = item(n)
              return el?.getAttribute('data-lane') === String(lane) && translateY(el) === top
            }),
          'the masonry places',
        )
      },
    )
    await step('the lanes stand side by side', async () => {
      const second = element.querySelector<HTMLElement>('.lt-list-item[data-lane="1"]')
      if (lanes > 1 && (second === null || second.offsetLeft < item(0)!.offsetWidth)) {
        throw new Error('lane 1 does not start after lane 0')
      }
    })
  },
}

export const template = <template>
  <ListStyles />
  <Surface
    @title="Masonry lanes"
    @caption="Items of different heights. Each item goes to the lane that ends first."
  >
    <LatticeList
      @items={{messages}}
      @label={{story.props.label}}
      @getItemId={{messageId}}
      @estimateSize={{50}}
      @lanes={{story.props.lanes}}
      as |message|
    >
      <MessageCard @message={{message}} />
    </LatticeList>
  </Surface>
</template>
