// LatticeList with @role="feed", @onLoadPrevious and @onLoadMore: the feed opens in the middle
// of the data and loads more items at both edges. While a load runs, the feed is busy and a
// loading row shows at that edge. The data has the items 0 to 199, so the loads stop there.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeList } from '@ember-lattice/ember'
import { Badge } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import Surface from '../surface.gts'
import { scrollTop } from '../data/fixtures.ts'
import { MessageArticle, makeMessages, messageId } from 'test-app/list/fixtures'
import type { Message } from 'test-app/list/fixtures'
import ListStyles from 'test-app/list/list-styles'

const FIRST = 0
const LAST = 199
const PAGE = 20

class Feed extends Component<{ Args: { label: string; delay: number } }> {
  @tracked items: Message[] = makeMessages(40, 100)

  /** Waits for the delay with a native timer, which the story tests do not wait for. */
  wait = () => new Promise(resolve => setTimeout(resolve, this.args.delay))

  previous = async () => {
    await this.wait()
    const first = this.items[0]!.n
    const from = Math.max(FIRST, first - PAGE)
    if (from < first) this.items = [...makeMessages(first - from, from), ...this.items]
  }

  more = async () => {
    await this.wait()
    const last = this.items.at(-1)!.n
    const count = Math.min(LAST, last + PAGE) - last
    if (count > 0) this.items = [...this.items, ...makeMessages(count, last + 1)]
  }

  get range() {
    return `Items ${this.items[0]!.n} to ${this.items.at(-1)!.n}`
  }

  <template>
    <ListStyles />
    <Surface
      @title="Feed load"
      @caption="The feed opens at item 100. It loads older items at the top and newer items at the bottom."
    >
      <:toolbar>
        <Badge @variant="secondary" data-range>{{this.range}}</Badge>
      </:toolbar>
      <:default>
        <LatticeList
          @items={{this.items}}
          @label={{@label}}
          @role="feed"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @onLoadPrevious={{this.previous}}
          @onLoadMore={{this.more}}
          as |item|
        >
          <MessageArticle @message={{item}} />
        </LatticeList>
      </:default>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/List/Feed load',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'News' },
    delay: { type: 'number', label: 'Load delay (ms)', defaultValue: 400, min: 0, max: 3000 },
  }),
  play: async ({ element, step }: PlayContext) => {
    const loading = (edge: string) =>
      element.querySelector(`.lt-list-loading[role="status"][data-edge="${edge}"]`) !== null
    const posinset = (id: string) =>
      Number(element.querySelector(`[data-item-id="${id}"]`)?.getAttribute('aria-posinset'))
    await step('at the start edge, the feed is busy and loads the older items', async () => {
      await until(
        () => loading('start') && query(element, '.lt-list').getAttribute('aria-busy') === 'true',
        'a loading row at the start',
      )
      await until(() => posinset('m100') > 20, 'the older items before item 100', 300)
    })
    await step('a scroll to the end loads the newer items', async () => {
      const scroller = query(element, '.lt-list-scroller')
      await until(
        () => {
          void scrollTop(scroller, scroller.scrollHeight)
          return loading('end')
        },
        'a loading row at the end',
        300,
      )
      await until(
        () => {
          void scrollTop(scroller, scroller.scrollHeight)
          return element.querySelector('[data-item-id="m199"]') !== null
        },
        'the last item',
        600,
      )
    })
    await step('at the end of the data, the loads stop', async () => {
      await until(() => element.querySelector('.lt-list-loading') === null, 'no loading row', 300)
    })
  },
}

export const template = <template>
  <Feed @label={{story.props.label}} @delay={{story.props.delay}} />
</template>
