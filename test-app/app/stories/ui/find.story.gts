// The engine form, on purpose: `FindModel` takes the table when it is made, and the grid takes the
// model as `@find`. With `@data`, the grid makes the table, so the model cannot exist before the
// grid. The template form cannot give `@find` (ADR 0028).
// Find: the find bar searches the cell text. The grid marks each match, marks the current match,
// and scrolls to it. Each render gets a new table and find model.
import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { FindBar, FindModel } from '@ember-lattice/ui'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, keyOn, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import Surface from '../surface.gts'

class FindDemo extends Component<{ Args: { label: string } }> {
  table = makeOrders(500)
  model = new FindModel(this.table)
  handle = LatticeGrid.stateHost()

  <template>
    <Surface @caption="Find text in the cells. Enter goes to the next match.">
      <FindBar @model={{this.model}} @grid={{this.handle}} />
      <div style="block-size: 300px; display: grid">
        <LatticeGrid
          @table={{this.table}}
          @label={{@label}}
          @rowHeight={{32}}
          @find={{this.model}}
          @stateHost={{this.handle}}
        />
      </div>
    </Surface>
  </template>
}

const match = (root: HTMLElement, row: string, column: string) =>
  root
    .querySelector(`.lt-body .lt-row[data-row-id="${row}"] [data-column-id="${column}"]`)
    ?.getAttribute('data-find-match')

export const story = {
  name: 'Lattice/UI/Find',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const input = query(element, '.lt-find input')
    const status = () => element.querySelector('.lt-find [role="status"]')?.textContent?.trim()
    await step('"SKU-0420" scrolls the grid to row 420, the current match', async () => {
      await fillIn(input, 'SKU-0420')
      await until(() => match(element, 'o420', 'sku') === 'current', 'the current match')
      if (document.activeElement !== input) throw new Error('the focus left the find input')
    })
    await step('"Ada" marks the current match and the other matches', async () => {
      await fillIn(input, 'Ada')
      await until(() => match(element, 'o0', 'customer') === 'current', 'o0 is current')
      await until(() => match(element, 'o5', 'customer') === 'match', 'o5 is a match')
      await until(() => status() === '1 of 100', 'the count 1 of 100')
    })
    await step('Enter goes to the next match', async () => {
      await keyOn(input, 'Enter')
      await until(() => match(element, 'o5', 'customer') === 'current', 'o5 is current')
      await until(() => status() === '2 of 100', 'the count 2 of 100')
    })
  },
}

export const template = <template><FindDemo @label={{story.props.label}} /></template>
