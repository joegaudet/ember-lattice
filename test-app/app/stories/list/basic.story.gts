// LatticeList: 500 items with variable heights. More than one lane makes a masonry layout.
import { LatticeList } from '@ember-lattice/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import { MessageCard, makeMessages, messageId } from 'test-app/list/fixtures'
import ListStyles from 'test-app/list/list-styles'

const messages = makeMessages(500)

export const story = {
  name: 'Lattice/List/Basic',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Messages' },
    lanes: { type: 'number', label: 'Lanes', defaultValue: 1, min: 1, max: 4, step: 1 },
  }),
  play: async ({ element, step }: PlayContext) => {
    const scroller = query(element, '.lt-list-scroller')
    const rendered = (id: string) => element.querySelector(`[data-item-id="${id}"]`) !== null
    await step('a scroll to the end renders the last item, and not the first', async () => {
      await until(() => {
        scroller.scrollTop = scroller.scrollHeight
        scroller.dispatchEvent(new Event('scroll'))
        return rendered('m499') && !rendered('m0')
      }, 'the last item')
    })
  },
}

export const template = <template>
  <ListStyles />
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
</template>
