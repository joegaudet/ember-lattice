import Component from '@glimmer/component'
import { LatticeGrid } from '@ember-lattice/ember'
import { FindBar, FindModel, SideBar } from '@ember-lattice/ui'
import { makeUiTable } from './data/ui-table.ts'

export default class SideBarFind extends Component {
  table = makeUiTable(200)
  find = new FindModel(this.table)
  // The grid handle: the find bar uses it to scroll the grid to the current match.
  grid = LatticeGrid.stateHost()

  <template>
    <div class='demo'>
      <FindBar @model={{this.find}} @grid={{this.grid}} />
      <div class='demo-frame demo-frame-tall'>
        <LatticeGrid
          @table={{this.table}}
          @label='Orders'
          @find={{this.find}}
          @stateHost={{this.grid}}
        >
          <:sideBar><SideBar @table={{this.table}} /></:sideBar>
        </LatticeGrid>
      </div>
    </div>
  </template>
}
