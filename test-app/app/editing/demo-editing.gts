// The editing demo: cell edit, popup edit on Status, ranges, the clipboard, the fill handle, undo,
// and a switch to full-row edit. The /editing route shows it.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { makeEditTable } from './fixtures.ts'

export default class DemoEditing extends Component {
  edit = makeEditTable(200, { popup: ['status'] })
  @tracked rowEdit = false
  @tracked editing = this.makeController()

  makeController() {
    return new EditController({ onCellEdit: this.edit.onCellEdit, rowEdit: this.rowEdit })
  }

  toggleRowEdit = () => {
    this.rowEdit = !this.rowEdit
    this.editing = this.makeController()
  }

  <template>
    <label>
      <input type="checkbox" checked={{this.rowEdit}} {{on "change" this.toggleRowEdit}} />
      Full-row edit
    </label>
    <div style="block-size: 70vh">
      <LatticeGrid
        @table={{this.edit.table}}
        @label="Items"
        @rowHeight={{32}}
        @editing={{this.editing}}
      />
    </div>
  </template>
}
