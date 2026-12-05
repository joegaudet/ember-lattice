// State persistence (@ember-lattice/state): the grid saves its state (the sort, the column
// widths and more) to a store. "Open a new grid" makes a new grid on the same store, and the
// new grid restores the saved state. `persistGridState` gets the state host of the grid, and the
// host gets the table when the grid makes it. The store here keeps the state in memory; an app uses
// `urlStore` or `localStore`.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import type Owner from '@ember/owner'
import { on } from '@ember/modifier'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridStateHandle } from '@ember-lattice/ember'
import { persistGridState } from '@ember-lattice/state'
import type { GridState, StateStore } from '@ember-lattice/state'
import { Badge, Button } from '@ember-joinery/ember'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import Surface from '../surface.gts'
import { demoColumns, demoRowId, demoRows } from 'test-app/grid/fixtures'
import { persistHost } from 'test-app/grid/table-of'

const KEY = 'orders'
const one = <T,>(value: T) => [value]

const rows = demoRows(50)
const columns = demoColumns(4)

class View {
  host: GridStateHandle = LatticeGrid.stateHost()
  persist: ReturnType<typeof persistGridState>
  n: number

  constructor(store: StateStore, n: number) {
    this.n = n
    this.persist = persistGridState(persistHost(this.host), { key: KEY, stores: [store], wait: 0 })
  }
}

class PersistedGrid extends Component<{ Args: { label: string } }> {
  @tracked saved: GridState | undefined
  @tracked view: View
  store: StateStore = {
    load: () => this.saved,
    save: (_key, state) => void (this.saved = state),
  }

  constructor(owner: Owner, args: { label: string }) {
    super(owner, args)
    this.view = new View(this.store, 1)
  }

  get summary() {
    const sorting = this.saved?.sorting?.[0]
    const sizing = Object.entries(this.saved?.columnSizing ?? {})
    const parts = [
      sorting ? `sort ${sorting.id} ${sorting.desc ? 'desc' : 'asc'}` : 'no sort',
      ...sizing.map(([id, size]) => `${id} ${size} px`),
    ]
    return parts.join(', ')
  }

  openNew = () => {
    this.view.persist.stop()
    this.view = new View(this.store, this.view.n + 1)
  }

  willDestroy() {
    super.willDestroy()
    this.view.persist.stop()
  }

  <template>
    <Surface
      @title="State persistence"
      @caption="Sort a column or change its width. The grid saves its state, and a new grid restores it."
    >
      <:toolbar>
        <Button @variant="outline" @size="sm" data-new-grid {{on "click" this.openNew}}>
          Open a new grid
        </Button>
        <Badge @variant="secondary" data-saved>Saved: {{this.summary}}</Badge>
        <Badge @variant="outline" data-generation>Grid {{this.view.n}}</Badge>
      </:toolbar>
      <:default>
        {{! A new view object makes a new grid element. }}
        {{#each (one this.view) as |view|}}
          <div style="block-size: 360px">
            <LatticeGrid
              @data={{rows}}
              @getRowId={{demoRowId}}
              @stateHost={{view.host}}
              @label={{@label}}
              @rowHeight={{32}}
              as |g|
            >
              {{#each columns as |c|}}
                <g.Column
                  @id={{c.id}}
                  @label={{c.label}}
                  @value={{c.value}}
                  @sortable={{true}}
                  @resizable={{true}}
                />
              {{/each}}
            </LatticeGrid>
          </div>
        {{/each}}
      </:default>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Data/State persistence',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Orders' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const sortOf = () =>
      element.querySelector('.lt-header-cell[data-column-id="c1"]')?.getAttribute('aria-sort') ??
      'none'
    let sorted = 'none'
    await step(
      'a click on the Column 1 header sorts it, and the store saves the sort',
      async () => {
        await click(query(element, '.lt-header-cell[data-column-id="c1"]'))
        await until(() => sortOf() !== 'none', 'the sort')
        sorted = sortOf()
        await until(
          () => query(element, '[data-saved]').textContent?.includes('sort c1') === true,
          'the saved sort',
        )
      },
    )
    await step('a new grid on the same store restores the sort', async () => {
      const old = query(element, '.lt-grid')
      await click(query(element, '[data-new-grid]'))
      await until(() => element.querySelector('.lt-grid') !== old, 'a new grid element')
      await until(() => sortOf() === sorted, `the sort ${sorted}`)
      if (query(element, '[data-generation]').textContent?.trim() !== 'Grid 2') {
        throw new Error('no second grid')
      }
    })
  },
}

export const template = <template><PersistedGrid @label={{story.props.label}} /></template>
