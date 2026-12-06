// External filter: the app filters the rows with `@externalFilter`. The filter reads tracked
// state, so a new minimum in the input filters the rows again. Each render makes a new grid.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { Input, Label } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { fillIn, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import type { DemoRow } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { expectEqual, firstText } from './helpers.ts'

const rows = demoRows(20)
const columns = demoColumns(3)

class FilteredGrid extends Component<{ Args: { label: string } }> {
  @tracked min = 10

  passes = (row: GridRow) => (row.original as DemoRow).index >= this.min

  setMin = (event: Event) => {
    const value = Number((event.target as HTMLInputElement).value)
    this.min = Number.isFinite(value) ? value : 0
  }

  <template>
    <Surface
      @height="360px"
      @caption="The grid shows only the rows with an index at or above the minimum."
    >
      <:toolbar>
        <Label for="filter-min">Minimum index</Label>
        <Input
          id="filter-min"
          type="number"
          min="0"
          max="20"
          value={{this.min}}
          style="inline-size: 8rem"
          {{on "input" this.setMin}}
        />
      </:toolbar>
      <:default>
        <LatticeGrid
          @data={{rows}}
          @getRowId={{demoRowId}}
          @label={{@label}}
          @rowHeight={{32}}
          @externalFilter={{this.passes}}
          as |g|
        >
          {{#each columns as |c|}}
            <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
          {{/each}}
        </LatticeGrid>
      </:default>
    </Surface>
  </template>
}

const rowCount = (root: HTMLElement) => query(root, '.lt-grid').getAttribute('aria-rowcount')

export const story = {
  name: 'Lattice/Grid/External filter',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('the filter shows the rows 10 to 19', async () => {
      expectEqual(rowCount(element), '11', 'ten rows and the header row')
      expectEqual(firstText(element, 'c0'), '10', 'the first row')
      expectEqual(
        query(element, '.lt-live [data-live="count"]').textContent?.trim(),
        '10 rows',
        'the live count',
      )
    })
    await step('a new minimum filters the rows again', async () => {
      await fillIn(query(element, '#filter-min'), '16')
      await until(() => rowCount(element) === '5', 'four rows and the header row')
      expectEqual(firstText(element, 'c0'), '16', 'the first row')
    })
  },
}

export const template = <template><FilteredGrid @label={{story.props.label}} /></template>
