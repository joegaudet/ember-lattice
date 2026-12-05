import Component from '@glimmer/component'
import { Card } from '@ember-joinery/ember'
import { EditController } from '@ember-lattice/editing'
import { LatticeGrid } from '@ember-lattice/ember'
import {
  DueEditor,
  OwnerCell,
  OwnerEditor,
  PriorityCell,
  PriorityEditor,
  ProgressCell,
  StatusCell,
  StatusEditor,
  TagsCell,
  TagsEditor,
} from './demos-custom-editors/editors.gts'
import { TaskList, taskId, toNumber } from './demos-custom-editors/tasks.ts'
import './demos-custom-editors/task-tracker.css'

/** A task tracker: a click on a cell opens its editor. Joinery components edit and show each value. */
export default class CustomEditors extends Component {
  tasks = new TaskList()
  editing = new EditController({ onCellEdit: this.tasks.onCellEdit })

  <template>
    <Card class='demo-shell' as |c|>
      <c.Header>
        <c.Title>Tasks</c.Title>
        <c.Description>Click a cell to edit it. Enter saves, Escape cancels.</c.Description>
      </c.Header>
      <c.Content>
        <div class='demo-frame demo-frame-tall task-tracker'>
          <LatticeGrid
            @data={{this.tasks.rows}}
            @getRowId={{taskId}}
            @label='Tasks'
            @rowHeight={{40}}
            @editing={{this.editing}}
            @editTrigger='singleClick'
            @stopEditingWhenCellsLoseFocus={{true}}
            as |g|
          >
            {{! @editor is the component that edits a value. @cell is the component that shows it. }}
            <g.Column @id='title' @label='Task' @size={{220}} @editor='input' />
            <g.Column
              @id='status'
              @label='Status'
              @size={{120}}
              @editor={{StatusEditor}}
              @cell={{StatusCell}}
            />
            <g.Column
              @id='owner'
              @label='Owner'
              @size={{190}}
              @editor={{OwnerEditor}}
              @cell={{OwnerCell}}
            />
            <g.Column
              @id='tags'
              @label='Tags'
              @size={{170}}
              @editor={{TagsEditor}}
              @cell={{TagsCell}}
              @editMode='popup'
            />
            <g.Column
              @id='priority'
              @label='Priority'
              @size={{130}}
              @editor={{PriorityEditor}}
              @cell={{PriorityCell}}
            />
            <g.Column
              @id='due'
              @label='Due'
              @size={{120}}
              @editor={{DueEditor}}
              @editMode='popup'
            />
            <g.Column
              @id='progress'
              @label='Progress'
              @size={{160}}
              @editor='number'
              @cell={{ProgressCell}}
              @parse={{toNumber}}
            />
          </LatticeGrid>
        </div>
      </c.Content>
    </Card>
  </template>
}
