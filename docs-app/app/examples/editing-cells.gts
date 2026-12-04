import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { EditController, rangeSummary } from '@ember-lattice/editing'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeEditableOrders } from './data/editable.ts'

export default class EditingCells extends Component {
  // 200 rows: a range drag past the bottom edge scrolls the grid.
  orders = makeEditableOrders(200)
  editing = new EditController({ onCellEdit: this.orders.onCellEdit })

  /** The status bar data of the selected cells. It renders again when the ranges change. */
  get summary() {
    const { count, sum } = rangeSummary(this.orders.table)
    return count ? `${count} cells, sum ${sum}` : 'No cells selected'
  }

  undo = () => this.editing.undo()
  redo = () => this.editing.redo()

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <Button @variant='outline' @size='sm' data-test-undo {{on 'click' this.undo}}>Undo</Button>
        <Button @variant='outline' @size='sm' data-test-redo {{on 'click' this.redo}}>Redo</Button>
        <span role='status' data-test-summary>{{this.summary}}</span>
      </div>
      <div class='demo-frame'>
        <LatticeGrid @table={{this.orders.table}} @label='Orders' @editing={{this.editing}} />
      </div>
    </div>
  </template>
}
