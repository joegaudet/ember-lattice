import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridFloatingFilter, QuickFilter, StatusBar } from '@ember-lattice/ui'
import { makeUiTable } from './data/ui-table.ts'

export default class UiFilters extends Component {
  table = makeUiTable()

  <template>
    <div class='demo'>
      <QuickFilter @table={{this.table}} @label='Search the orders' />
      <div class='demo-frame'>
        <LatticeGrid @table={{this.table}} @label='Orders' @floatingFilter={{GridFloatingFilter}} />
      </div>
      <StatusBar @table={{this.table}} />
    </div>
  </template>
}
