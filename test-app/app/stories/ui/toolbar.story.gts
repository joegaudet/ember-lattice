// The toolbar over a grid: the quick filter, the density switch and a block for an export
// button. Each render gets a new table.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { Toolbar } from '@ember-lattice/ui'
import type { Density } from '@ember-lattice/ui'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, fillIn, query, until } from '../play.ts'
import { makeOrders } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

type OnDensity = (density: Density) => unknown

class ToolbarDemo extends Component<{
  Args: { label: string; onDensityChange: OnDensity; onExport: () => unknown }
}> {
  table = makeOrders(20)
  @tracked density: Density = 'normal'

  setDensity = (density: Density) => {
    this.density = density
    this.args.onDensityChange(density)
  }

  <template>
    <Surface @caption="Search the rows, or change the density of the grid.">
      <Toolbar @table={{this.table}} @onDensityChange={{this.setDensity}}>
        <:export>
          <Button @variant="outline" @size="sm" {{on "click" @onExport}}>Export CSV</Button>
        </:export>
      </Toolbar>
      <div style="block-size: 400px">
        <LatticeGrid @table={{this.table}} @label={{@label}} @density={{this.density}} />
      </div>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/UI/Toolbar',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  actions: createStoryActions({
    onDensityChange: (density: Density) => `density ${density}`,
    onExport: () => 'export',
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('a toolbar with a name, a search and the export block', () => {
      const name = query(element, '[role="toolbar"]').getAttribute('aria-label')
      if (name !== 'Grid tools') throw new Error(`the toolbar name is ${name}`)
      query(element, '[role="toolbar"] input[type="search"]')
      const button = query(element, '[role="toolbar"] button:not([role])')
      if (button.textContent?.trim() !== 'Export CSV') throw new Error('no export button')
    })
    await step('"Compact" makes the grid compact', async () => {
      const compact = query(element, '[role="radio"][data-density="compact"]')
      await click(compact)
      await until(() => compact.getAttribute('aria-checked') === 'true', 'Compact is checked')
      await until(
        () => element.querySelector('.lt-grid[data-lt-density="compact"]') !== null,
        'the compact grid',
      )
    })
    await step('the search keeps the rows of Ada', async () => {
      await fillIn(query(element, '[role="toolbar"] input[type="search"]'), 'ada')
      await until(() => same(rowIds(element), ['o0', 'o5', 'o10', 'o15']), 'the rows of Ada')
    })
  },
}

export const template = <template>
  <ToolbarDemo
    @label={{story.props.label}}
    @onDensityChange={{story.actions.onDensityChange}}
    @onExport={{story.actions.onExport}}
  />
</template>
