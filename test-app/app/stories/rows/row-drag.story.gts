// LatticeGrid: row drag. The handle in the first column moves a row with the pointer, and
// Alt+ArrowUp and Alt+ArrowDown move the row of the active cell. The app moves the row in its
// data (`@onRowMove`), gives the grid the new `@data`, and the grid announces the move.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRowMove } from '@ember-lattice/ember'
import { Kbd } from '@ember-joinery/ember'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { center, drag, keyOn, query, until } from '../play.ts'
import { demoColumns, demoRowId, demoRows, valueIn } from 'test-app/grid/fixtures'
import type { DemoRow } from 'test-app/grid/fixtures'
import Surface from '../surface.gts'
import { cell, row, text } from './dom.ts'

const columns = demoColumns(3, 1)

class DraggableRows extends Component<{
  Args: { label: string; onRowMove: (move: GridRowMove) => unknown }
}> {
  @tracked data: DemoRow[] = demoRows(10)

  move = (move: GridRowMove) => {
    this.args.onRowMove(move)
    const data = [...this.data]
    const [moved] = data.splice(move.fromIndex, 1)
    if (moved) data.splice(move.toIndex, 0, moved)
    this.data = data
  }

  <template>
    <LatticeGrid
      @data={{this.data}}
      @getRowId={{demoRowId}}
      @label={{@label}}
      @rowHeight={{32}}
      @onRowMove={{this.move}}
      as |g|
    >
      <g.Column @id="c0" @label="Column 0" @value={{valueIn 0}} @rowDrag={{true}} />
      {{#each columns as |c|}}
        <g.Column @id={{c.id}} @label={{c.label}} @value={{c.value}} />
      {{/each}}
    </LatticeGrid>
  </template>
}

export const story = {
  name: 'Lattice/Grid/Rows/Row drag',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  actions: createStoryActions({
    onRowMove: ({ row: r, fromIndex, toIndex }: GridRowMove) =>
      `move ${r.id} from ${fromIndex} to ${toIndex}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    // Column 1 shows `<index>:1`, so it names the row in each check.
    const name = (aria: number) => text(element, cell(aria, 2))
    await step('a pointer drag moves row r1 to the place of row r4', async () => {
      await until(() => name(3) === '1:1', 'row r1 at aria row 3')
      await drag(
        query(element, `${cell(3, 1)} .lt-row-drag-handle`),
        center(query(element, row(6))),
      )
      await until(() => name(6) === '1:1', 'row r1 at aria row 6')
    })
    await step('Alt+ArrowDown moves the row of the active cell down by one', async () => {
      const before = name(4)
      const active = query(element, cell(4, 2))
      active.focus()
      await keyOn(active, 'ArrowDown', { altKey: true })
      await until(() => name(5) === before, 'the row one place down')
      await until(
        () => text(element, '[data-live="message"]') === 'Moved row 3 to row 4',
        'the announcement',
      )
      await until(
        () => query(element, cell(5, 2)).getAttribute('tabindex') === '0',
        'the active cell follows the row',
      )
    })
  },
}

export const template = <template>
  <Surface
    @height="400px"
    @title="Row drag"
    @caption="Drag a row by its handle, or press Alt with an arrow key to move the active row."
  >
    <:toolbar>
      <span style="font-size: 0.8125rem; color: var(--muted-foreground)">
        {{! The Kbd text uses the foreground color: the default color fails the contrast check. }}
        <Kbd style="color: var(--foreground)">Alt</Kbd>
        +
        <Kbd style="color: var(--foreground)">↑</Kbd>
        /
        <Kbd style="color: var(--foreground)">↓</Kbd>
        moves the row
      </span>
    </:toolbar>
    <:default>
      <DraggableRows @label={{story.props.label}} @onRowMove={{story.actions.onRowMove}} />
    </:default>
  </Surface>
</template>
