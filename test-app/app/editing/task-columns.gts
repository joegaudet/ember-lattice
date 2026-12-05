// The task columns of `makeTaskTable` in the template form (ADR 0028), for the tests of the
// custom editors. Put `<TaskColumns>` in the block of a `LatticeGrid` with
// `@data={{tasks.rows}}` (an `EditableTasks`), `@getRowId={{taskId}}` and
// `@features={{rangeFeatures}}`. Each column has a Joinery editor, and most have a renderer.
import Component from '@glimmer/component'
import type { GridColumns, GridEditTrigger } from '@ember-lattice/ember'
import {
  DateEditor,
  ProgressCell,
  RatingCell,
  RatingEditor,
  StatusCell,
  StatusEditor,
  TagsCell,
  TagsEditor,
} from './joinery-editors.gts'
import type { Task } from './joinery-editors.gts'

export interface TaskColumnsSignature {
  Args: {
    /** The declarations that the grid yields: `as |g|`. */
    g: GridColumns<Task>
    /** The pointer action that opens the editor, by column ID (`@editTrigger`). */
    trigger?: Partial<Record<string, GridEditTrigger>>
  }
}

// Narrow columns: all six are in the view, so no column is virtual.
const SIZE = 110

export default class TaskColumns extends Component<TaskColumnsSignature> {
  /** The edit trigger of a column in `@trigger`. */
  triggerOf = (id: string): GridEditTrigger | undefined => this.args.trigger?.[id]

  <template>
    <@g.Column
      @id="title"
      @label="Title"
      @size={{SIZE}}
      @editor="input"
      @editTrigger={{this.triggerOf "title"}}
    />
    <@g.Column
      @id="status"
      @label="Status"
      @size={{SIZE}}
      @editor={{StatusEditor}}
      @cell={{StatusCell}}
      @editTrigger={{this.triggerOf "status"}}
    />
    <@g.Column
      @id="tags"
      @label="Tags"
      @size={{SIZE}}
      @editor={{TagsEditor}}
      @cell={{TagsCell}}
      @editMode="popup"
      @editTrigger={{this.triggerOf "tags"}}
    />
    <@g.Column
      @id="rating"
      @label="Rating"
      @size={{SIZE}}
      @editor={{RatingEditor}}
      @cell={{RatingCell}}
      @editTrigger={{this.triggerOf "rating"}}
    />
    <@g.Column
      @id="due"
      @label="Due"
      @size={{SIZE}}
      @editor={{DateEditor}}
      @editMode="popup"
      @editTrigger={{this.triggerOf "due"}}
    />
    <@g.Column
      @id="done"
      @label="Done"
      @size={{SIZE}}
      @editor="number"
      @cell={{ProgressCell}}
      @editTrigger={{this.triggerOf "done"}}
    />
  </template>
}
