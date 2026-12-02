// The side bar: a Joinery tab strip (APG tabs) that opens the columns panel and the filters panel.
// A click on the open tab closes the panel, as in AG Grid.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Tabs } from '@ember-joinery/primitives/tabs'
import { ColumnsPanel } from './columns-panel.gts'
import { ColumnFilter } from './filter/column-filter.gts'
import type { UiTable } from './types.ts'

export type SideBarPanel = 'columns' | 'filters'

export interface SideBarSignature {
  Element: HTMLDivElement
  Args: {
    table: UiTable
    /** The panel that is open at first. Default: none. */
    defaultPanel?: SideBarPanel
  }
}

export class SideBar extends Component<SideBarSignature> {
  @tracked panel: string = this.args.defaultPanel ?? ''
  private wasOpen = false

  get filterColumns() {
    return this.args.table.getAllLeafColumns().filter(c => !!c.setFilterValue)
  }

  select = (value: string) => (this.panel = value)

  /** Before the tabs select on `mousedown` (capture runs first): was this panel open? */
  remember = (value: string) => (this.wasOpen = this.panel === value)

  toggle = (value: string) => {
    if (this.wasOpen && this.panel === value) this.panel = ''
    this.wasOpen = false
  }

  <template>
    <Tabs
      class='lt-side-bar'
      @value={{this.panel}}
      @onValueChange={{this.select}}
      @orientation='vertical'
      @activationMode='manual'
      ...attributes
      as |t|
    >
      <t.List class='lt-side-bar-tabs' aria-label='Tool panels'>
        <t.Trigger
          @value='columns'
          data-panel='columns'
          {{on 'mousedown' (fn this.remember 'columns') capture=true}}
          {{on 'click' (fn this.toggle 'columns')}}
        >Columns</t.Trigger>
        <t.Trigger
          @value='filters'
          data-panel='filters'
          {{on 'mousedown' (fn this.remember 'filters') capture=true}}
          {{on 'click' (fn this.toggle 'filters')}}
        >Filters</t.Trigger>
      </t.List>
      <t.Content class='lt-side-bar-panel' @value='columns'>
        <ColumnsPanel @table={{@table}} />
      </t.Content>
      <t.Content class='lt-side-bar-panel' @value='filters'>
        {{#each this.filterColumns as |column|}}
          <ColumnFilter @column={{column}} />
        {{/each}}
      </t.Content>
    </Tabs>
  </template>
}
