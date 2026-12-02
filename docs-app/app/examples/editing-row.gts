import Component from '@glimmer/component'
import { EditController } from '@ember-lattice/editing'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeEditableOrders } from './data/editable.ts'

export default class EditingRow extends Component {
  orders = makeEditableOrders()
  // Full-row edit: Enter opens one control over each editable cell of the row.
  editing = new EditController({ onCellEdit: this.orders.onCellEdit, rowEdit: true })

  <template>
    <div class='demo-frame'>
      <LatticeGrid @table={{this.orders.table}} @label='Orders' @editing={{this.editing}} />
    </div>
  </template>
}
