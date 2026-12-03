// The UI demo: the toolbar, find, the column menus in the headers, the floating filters, the
// side bar and the cell context menu, on one grid. The /ui route shows it.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeGrid } from '@ember-lattice/ember'
import {
  FindBar,
  FindModel,
  GridContextMenu,
  GridFloatingFilter,
  SideBar,
  StatusBar,
  Toolbar,
} from '@ember-lattice/ui'
import type { Density } from '@ember-lattice/ui'
import { makeOrders } from './fixtures.ts'

export default class DemoUi extends Component {
  table = makeOrders(5000, undefined, { headerMenus: true })
  find = new FindModel(this.table)
  handle = LatticeGrid.stateHost()
  @tracked density: Density = 'normal'

  setDensity = (density: Density) => (this.density = density)

  <template>
    <Toolbar @table={{this.table}} @onDensityChange={{this.setDensity}} />
    <FindBar @model={{this.find}} @grid={{this.handle}} />
    <div style="block-size: 65vh">
      <LatticeGrid
        @table={{this.table}}
        @label="Orders"
        @density={{this.density}}
        @find={{this.find}}
        @stateHost={{this.handle}}
        @floatingFilter={{GridFloatingFilter}}
      >
        <:sideBar><SideBar @table={{this.table}} /></:sideBar>
        <:contextMenu as |menu|><GridContextMenu @menu={{menu}} /></:contextMenu>
      </LatticeGrid>
    </div>
    <StatusBar @table={{this.table}} />
  </template>
}
