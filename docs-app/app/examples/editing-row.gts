import Component from '@glimmer/component'
import { EditController } from '@ember-lattice/editing'
import { LatticeGrid } from '@ember-lattice/ember'
import { money, STATUSES, statusText } from './data/orders.ts'
import { EditableOrders, orderId, toNumber } from './data/editable.ts'

export default class EditingRow extends Component {
  orders = new EditableOrders()
  // Full-row edit: Enter opens one control over each editable cell of the row.
  editing = new EditController({ onCellEdit: this.orders.onCellEdit, rowEdit: true })

  <template>
    <div class='demo-frame'>
      <LatticeGrid
        @data={{this.orders.rows}}
        @getRowId={{orderId}}
        @label='Orders'
        @editing={{this.editing}}
        as |g|
      >
        <g.Column @id='id' @label='Order' @size={{80}} />
        <g.Column @id='customer' @label='Customer' @size={{180}} @editor='input' />
        <g.Column
          @id='status'
          @label='Status'
          @size={{120}}
          @editor='select'
          @options={{STATUSES}}
          @format={{statusText}}
        />
        <g.Column
          @id='total'
          @label='Total'
          @size={{110}}
          @editor='number'
          @parse={{toNumber}}
          @format={{money}}
          @align='end'
        />
      </LatticeGrid>
    </div>
  </template>
}
