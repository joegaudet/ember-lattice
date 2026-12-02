// The editing demo: cell edit, popup edit on Status, ranges, the clipboard, the fill handle, undo,
// and a switch to full-row edit. The /editing route shows it.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'
import { Label, Switch } from '@ember-joinery/ember'
import DemoPage from '../components/demo-page.gts'
import { makeEditTable } from './fixtures.ts'

export default class DemoEditing extends Component {
  edit = makeEditTable(200, { popup: ['status'] })
  @tracked rowEdit = false
  @tracked editing = this.makeController()

  makeController() {
    return new EditController({ onCellEdit: this.edit.onCellEdit, rowEdit: this.rowEdit })
  }

  setRowEdit = (rowEdit: boolean) => {
    this.rowEdit = rowEdit
    this.editing = this.makeController()
  }

  <template>
    <DemoPage
      @title="Editing"
      @summary="Cell edit, popup edit on Status, ranges, the clipboard, the fill handle, and undo and redo."
    >
      <:actions>
        <Switch id="demo-row-edit" @checked={{this.rowEdit}} @onCheckedChange={{this.setRowEdit}} />
        <Label for="demo-row-edit">Full-row edit</Label>
      </:actions>
      <:default>
        <div style="block-size: 70vh">
          <LatticeGrid
            @table={{this.edit.table}}
            @label="Items"
            @rowHeight={{32}}
            @editing={{this.editing}}
          />
        </div>
      </:default>
    </DemoPage>
  </template>
}
