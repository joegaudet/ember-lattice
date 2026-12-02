import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { EditController } from '@ember-lattice/editing'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeEditableOrders } from './data/editable.ts'

export default class EditingBatch extends Component {
  orders = makeEditableOrders()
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
        <LatticeGrid @table={{this.orders.table}} @label='Orders' @editing={{this.editing}} />
      </div>
    </div>
  </template>
}
