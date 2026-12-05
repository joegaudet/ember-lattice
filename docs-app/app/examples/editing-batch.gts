import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { EditController } from '@ember-lattice/editing'
import { LatticeGrid } from '@ember-lattice/ember'
import { money, STATUSES, statusText } from './data/orders.ts'
import { EditableOrders, orderId, toNumber } from './data/editable.ts'

export default class EditingBatch extends Component {
  orders = new EditableOrders()
  // Batch edit: each edit is staged. Nothing saves until `commitAll()`.
  editing = new EditController({ onCellEdit: this.orders.onCellEdit, batch: true })

  commit = () => this.editing.commitAll()
  discard = () => this.editing.discard()

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <span role='status' data-test-dirty>{{this.editing.dirtyCount}} staged</span>
        <Button @size='sm' data-test-commit {{on 'click' this.commit}}>Save all</Button>
        <Button
          @variant='outline'
          @size='sm'
          data-test-discard
          {{on 'click' this.discard}}
        >Discard</Button>
      </div>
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
    </div>
  </template>
}
