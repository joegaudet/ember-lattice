// Column hiding: a switch for each column shows or hides it. A hidden column is not rendered and
// is not in `aria-colcount`. The "Hide Column 1" control hides Column 1 too. Each render gets a
// new table.
import Component from '@glimmer/component'
import { fn } from '@ember/helper'
import { modifier } from 'ember-modifier'
import { LatticeGrid } from '@ember-lattice/ember'
import { Label, Switch } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import { makeTable } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expectEqual, headerIds } from './helpers.ts'

const COLUMNS = ['c0', 'c1', 'c2', 'c3']

class HidingGrid extends Component<{ Args: { label: string; hideColumn1: boolean } }> {
  table = makeTable({ rowCount: 20, colCount: 4 })

  /** Applies the "Hide Column 1" control after each render where it changes. */
  syncControl = modifier((_el: HTMLElement, [hide]: [boolean]) => {
    this.setVisible('c1', !hide)
  })

  isVisible = (id: string) => this.table.atoms.columnVisibility.get()[id] !== false

  setVisible = (id: string, visible: boolean) => {
    this.table.setColumnVisibility(old => ({ ...old, [id]: visible }))
  }

  <template>
    <Surface @height="360px" @caption="Use the switches to show or hide a column.">
      <:toolbar>
        {{#each COLUMNS as |id index|}}
          <div style="display: flex; align-items: center; gap: 8px">
            <Switch
              id="show-{{id}}"
              @checked={{this.isVisible id}}
              @onCheckedChange={{fn this.setVisible id}}
              data-test-show={{id}}
            />
            <Label for="show-{{id}}">Column {{index}}</Label>
          </div>
        {{/each}}
      </:toolbar>
      <:default>
        <div style="block-size: 100%" {{this.syncControl @hideColumn1}}>
          <LatticeGrid @table={{this.table}} @label={{@label}} @rowHeight={{32}} />
        </div>
      </:default>
    </Surface>
  </template>
}

const colCount = (root: HTMLElement) => query(root, '.lt-grid').getAttribute('aria-colcount')

export const story = {
  name: 'Lattice/Grid/Columns/Hiding',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
    hideColumn1: { type: 'boolean', label: 'Hide Column 1', defaultValue: false },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the switch of Column 2 hides it, and it is not counted', async () => {
      await click(query(element, '[data-test-show="c2"]'))
      await until(() => !headerIds(element).includes('c2'), 'Column 2 is hidden')
      expectEqual(colCount(element), '3', 'aria-colcount')
      const cell = query(element, '.lt-body .lt-row[aria-rowindex="2"] [data-column-id="c3"]')
      expectEqual(cell.getAttribute('aria-colindex'), '3', 'Column 3 moves to place 3')
    })
    await step('the switch again shows Column 2', async () => {
      await click(query(element, '[data-test-show="c2"]'))
      await until(() => headerIds(element).includes('c2'), 'Column 2 is back')
      expectEqual(colCount(element), '4', 'aria-colcount')
    })
    await step('the "Hide Column 1" control hides Column 1', async () => {
      story.props.hideColumn1 = true
      try {
        await until(() => !headerIds(element).includes('c1'), 'Column 1 is hidden')
        const toggle = query(element, '[data-test-show="c1"]')
        expectEqual(toggle.getAttribute('aria-checked'), 'false', 'the switch follows')
      } finally {
        story.props.hideColumn1 = false
      }
      await until(() => headerIds(element).includes('c1'), 'Column 1 is back')
    })
  },
}

export const template = <template>
  <HidingGrid @label={{story.props.label}} @hideColumn1={{story.props.hideColumn1}} />
</template>
