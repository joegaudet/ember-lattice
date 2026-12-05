import Component from '@glimmer/component'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { cellSelectionFeature } from '@ember-lattice/core'
import { EditController, rangeSummary } from '@ember-lattice/editing'
import { LatticeGrid } from '@ember-lattice/ember'
import { money, STATUSES, statusText } from './data/orders.ts'
import { EditableOrders, orderId, toNumber } from './data/editable.ts'

// Ranges, the clipboard and the fill handle need cell selection. The ranges stay after a save.
const features = { cellSelectionFeature }
const options = { autoResetCellSelection: false }

/** The text of the selected cells. It renders again when the ranges change. */
const summaryOf = (table: Parameters<typeof rangeSummary>[0]) => {
  const { count, sum } = rangeSummary(table)
  return count ? `${count} cells, sum ${sum}` : 'No cells selected'
}

export default class EditingCells extends Component {
  orders = new EditableOrders()
  editing = new EditController({ onCellEdit: this.orders.onCellEdit })

  undo = () => this.editing.undo()
  redo = () => this.editing.redo()

  <template>
    <div class='demo-frame'>
      <LatticeGrid
        @data={{this.orders.rows}}
        @getRowId={{orderId}}
        @features={{features}}
        @tableOptions={{options}}
        @label='Orders'
        @editing={{this.editing}}
      >
        <:columns as |g|>
          <g.Column @id='id' @label='Order' @size={{80}} />
          {{! @editor makes a column editable: a Formwright control name or a component. }}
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
        </:columns>
        <:toolbar as |grid|>
          <div class='demo-controls demo-bar'>
            <Button
              @variant='outline'
              @size='sm'
              data-test-undo
              {{on 'click' this.undo}}
            >Undo</Button>
            <Button
              @variant='outline'
              @size='sm'
              data-test-redo
              {{on 'click' this.redo}}
            >Redo</Button>
            <span role='status' data-test-summary>{{summaryOf grid.table}}</span>
          </div>
        </:toolbar>
      </LatticeGrid>
    </div>
  </template>
}
