// LatticeList with @role="listbox": the APG listbox pattern. The list is one tab stop. The
// arrows, Home and End move the focus, Space selects, and with multiselect, Shift and an arrow
// extend the selection. Each render starts with no selection.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeList } from '@ember-lattice/ember'
import { Badge } from '@ember-joinery/ember'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { press, query, until } from '../play.ts'
import Surface from '../surface.gts'
import { MessageText, makeMessages, messageId } from 'test-app/list/fixtures'
import ListStyles from 'test-app/list/list-styles'

const messages = makeMessages(200)

interface Args {
  label: string
  multiselect: boolean
  onSelectionChange: (selected: Set<string>) => unknown
}

class Listbox extends Component<{ Args: Args }> {
  @tracked selected = new Set<string>()

  change = (next: Set<string>) => {
    this.args.onSelectionChange(next)
    this.selected = next
  }

  get count() {
    return this.selected.size
  }

  <template>
    <ListStyles />
    <Surface
      @title="Listbox selection"
      @caption="Focus the list. Use the arrows, Home and End to move, and Space to select."
    >
      <:toolbar>
        <Badge @variant="secondary" data-count>{{this.count}} selected</Badge>
      </:toolbar>
      <:default>
        <LatticeList
          @items={{messages}}
          @label={{@label}}
          @role="listbox"
          @multiselect={{@multiselect}}
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @selection={{this.selected}}
          @onSelectionChange={{this.change}}
          as |item|
        >
          <MessageText @message={{item}} />
        </LatticeList>
      </:default>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/List/Listbox selection',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Messages' },
    multiselect: { type: 'boolean', label: 'Multiselect', defaultValue: false },
  }),
  actions: createStoryActions({
    onSelectionChange: (selected: Set<string>) => `selection ${[...selected].join(', ')}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    const option = (id: string) => query(element, `.lt-list-item[data-item-id="${id}"]`)
    await step('the list is one tab stop', async () => {
      const stops = element.querySelectorAll('.lt-list [tabindex="0"]').length
      if (stops !== 1) throw new Error(`${stops} tab stops`)
    })
    await step('ArrowDown moves the focus to the next option', async () => {
      option('m0').focus()
      await press('ArrowDown')
      await until(() => document.activeElement === option('m1'), 'm1 has the focus')
    })
    await step('Space selects the option with the focus', async () => {
      await press(' ')
      await until(() => option('m1').getAttribute('aria-selected') === 'true', 'm1 selected')
      await until(
        () => query(element, '[data-count]').textContent?.trim() === '1 selected',
        'count',
      )
    })
    await step('End moves the focus to the last option', async () => {
      await press('End')
      await until(
        () => document.activeElement?.getAttribute('data-item-id') === 'm199',
        'm199 has the focus',
      )
    })
  },
}

export const template = <template>
  <Listbox
    @label={{story.props.label}}
    @multiselect={{story.props.multiselect}}
    @onSelectionChange={{story.actions.onSelectionChange}}
  />
</template>
