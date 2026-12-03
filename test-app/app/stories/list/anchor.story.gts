// LatticeList with @anchor="end", as in a chat: the list starts at the bottom, and stays at the
// bottom when a new message comes. When older messages load above, the items in view stay
// still. Each render starts with new data.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { LatticeList } from '@ember-lattice/ember'
import { Button } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, tick, until } from '../play.ts'
import Surface from '../surface.gts'
import { scrollTop } from '../data/fixtures.ts'
import { MessageCard, makeMessages, messageId } from 'test-app/list/fixtures'
import type { Message } from 'test-app/list/fixtures'
import ListStyles from 'test-app/list/list-styles'

class Chat extends Component<{ Args: { label: string } }> {
  @tracked items: Message[] = makeMessages(60)

  add = () => {
    const last = this.items.at(-1)!.n
    this.items = [...this.items, ...makeMessages(1, last + 1)]
  }

  loadEarlier = () => {
    const first = this.items[0]!.n
    this.items = [...makeMessages(10, first - 10), ...this.items]
  }

  <template>
    <ListStyles />
    <Surface
      @title="Scroll anchor"
      @caption="A chat: the list stays at the bottom when a message comes, and stays still when older messages load above."
    >
      <:toolbar>
        <Button @size="sm" data-add {{on "click" this.add}}>New message</Button>
        <Button @variant="outline" @size="sm" data-earlier {{on "click" this.loadEarlier}}>
          Load earlier
        </Button>
      </:toolbar>
      <:default>
        <LatticeList
          @items={{this.items}}
          @label={{@label}}
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @anchor="end"
          as |item|
        >
          <MessageCard @message={{item}} />
        </LatticeList>
      </:default>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/List/Anchor',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Chat' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const scroller = query(element, '.lt-list-scroller')
    const atBottom = () => scroller.scrollHeight - scroller.clientHeight - scroller.scrollTop < 2
    const topOf = (id: string) =>
      query(element, `.lt-list-item[data-item-id="${id}"]`).getBoundingClientRect().top -
      scroller.getBoundingClientRect().top
    const settle = async () => {
      for (let i = 0; i < 4; i++) await tick()
    }
    await step('the list starts at the bottom', async () => {
      await until(atBottom, 'at the bottom')
      await settle()
    })
    await step('a new message shows, and the list stays at the bottom', async () => {
      await click(query(element, '[data-add]'))
      await until(
        () => element.querySelector('[data-item-id="m60"]') !== null && atBottom(),
        'm60 at the bottom',
      )
    })
    await step('older messages load above, and the items in view stay still', async () => {
      await scrollTop(scroller, scroller.scrollTop - 600)
      await settle()
      const id = element
        .querySelector('.lt-list-item:not([data-held])')
        ?.getAttribute('data-item-id')
      if (!id) throw new Error('no item in view')
      const before = topOf(id)
      const scrolled = scroller.scrollTop
      await click(query(element, '[data-earlier]'))
      // The list adds the height of the new items above to the scroll offset.
      await until(() => scroller.scrollTop > scrolled, 'a larger scroll offset')
      await settle()
      const after = topOf(id)
      if (Math.abs(after - before) >= 1) throw new Error(`${id} moved from ${before} to ${after}`)
      if (atBottom()) throw new Error('the list moved to the bottom')
    })
  },
}

export const template = <template><Chat @label={{story.props.label}} /></template>
