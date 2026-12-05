// The toolbar over a grid: the quick filter, the density switch and a block for an export
// button. The toolbar is in the toolbar block of the grid. Each render gets a new table.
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
import { uiTable } from 'test-app/grid/table-of'
import { features, orderId, orderOptions, orderRows } from 'test-app/ui/fixtures'
import { rowIds, same } from './helpers.ts'
import Surface from '../surface.gts'

type OnDensity = (density: Density) => unknown

const rows = orderRows(20)

class ToolbarDemo extends Component<{
  Args: { label: string; onDensityChange: OnDensity; onExport: () => unknown }
}> {
  @tracked density: Density = 'normal'

  setDensity = (density: Density) => {
    this.density = density
    this.args.onDensityChange(density)
  }

  <template>
    <Surface @caption="Search the rows, or change the density of the grid.">
      <div style="display: grid; grid-template-rows: auto 400px">
        <LatticeGrid
          @data={{rows}}
          @getRowId={{orderId}}
          @features={{features}}
          @tableOptions={{orderOptions}}
          @density={{this.density}}
          @label={{@label}}
        >
          <:columns as |g|>
            <g.ColumnGroup @id="who" @label="Who" as |who|>
              <who.Column @id="customer" @label="Customer" @filterFn="node" @filter="text" />
              <who.Column @id="city" @label="City" @filterFn="node" @filter="set" />
            </g.ColumnGroup>
            <g.Column
              @id="amount"
              @label="Amount"
              @filterFn="node"
              @filter="number"
              @sortFn="basic"
            />
            <g.Column @id="placed" @label="Placed" @filterFn="node" @filter="date" />
            <g.Column @id="sku" @label="SKU" @filterFn="node" @filter="set" />
          </:columns>
          <:toolbar as |grid|>
            <Toolbar @table={{uiTable grid.table}} @onDensityChange={{this.setDensity}}>
              <:export>
                <Button @variant="outline" @size="sm" {{on "click" @onExport}}>Export CSV</Button>
              </:export>
            </Toolbar>
          </:toolbar>
        </LatticeGrid>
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
