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
import { makeTaskTable } from './demos-custom-editors/tasks.ts'
import './demos-custom-editors/task-tracker.css'

/** A task tracker: a click on a cell opens its editor. Joinery components edit and show each value. */
export default class CustomEditors extends Component {
  tasks = makeTaskTable([
    {
      id: 'title',
      accessorKey: 'title',
      header: 'Task',
      size: 220,
      meta: { lattice: { editor: 'input' } },
    },
    {
      id: 'status',
      accessorKey: 'status',
      header: 'Status',
      size: 120,
      meta: { lattice: { editor: StatusEditor, cell: StatusCell } },
    },
    {
      id: 'owner',
      accessorKey: 'owner',
      header: 'Owner',
      size: 190,
      meta: { lattice: { editor: OwnerEditor, cell: OwnerCell } },
    },
    {
      id: 'tags',
      accessorKey: 'tags',
      header: 'Tags',
      size: 170,
      meta: { lattice: { editor: TagsEditor, cell: TagsCell, editMode: 'popup' } },
    },
    {
      id: 'priority',
      accessorKey: 'priority',
      header: 'Priority',
      size: 130,
      meta: { lattice: { editor: PriorityEditor, cell: PriorityCell } },
    },
    {
      id: 'due',
      accessorKey: 'due',
      header: 'Due',
      size: 120,
      meta: { lattice: { editor: DueEditor, editMode: 'popup' } },
    },
    {
      id: 'progress',
      accessorKey: 'progress',
      header: 'Progress',
      size: 160,
      meta: {
        lattice: { editor: 'number', cell: ProgressCell, parse: (text: string) => Number(text) },
      },
    },
  ])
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
            @table={{this.tasks.table}}
            @label='Tasks'
            @rowHeight={{40}}
            @editing={{this.editing}}
            @editTrigger='singleClick'
            @stopEditingWhenCellsLoseFocus={{true}}
          />
        </div>
      </c.Content>
    </Card>
  </template>
}
