// The columns of `makeEditTable` in the template form (ADR 0028), for the editing tests. Put
// `<ItemColumns>` in the block of a `LatticeGrid` with `@data={{items.rows}}` (an
// `EditableItems`), `@getRowId={{itemId}}`, `@features={{rangeFeatures}}` and
// `@tableOptions={{keepRanges}}`. It declares the six item columns with their editors.
import Component from '@glimmer/component'
import type { GridColumns, GridEditTrigger } from '@ember-lattice/ember'
import { STATUSES, aNumber, codeOf, required, toNumber } from './fixtures.ts'
import type { Item } from './fixtures.ts'

export interface ItemColumnsSignature {
  Args: {
    /** The declarations that the grid yields: `as |g|`. */
    g: GridColumns<Item>
    /** The IDs of the columns that open their editor under the cell (`@editMode="popup"`). */
    popup?: readonly string[]
    /** The pointer action that opens the editor, by column ID (`@editTrigger`). */
    trigger?: Partial<Record<string, GridEditTrigger>>
  }
}

export default class ItemColumns extends Component<ItemColumnsSignature> {
  /** `popup` for a column in `@popup`. Else no value, so the column has no edit mode. */
  mode = (id: string): 'popup' | undefined => (this.args.popup?.includes(id) ? 'popup' : undefined)

  /** The edit trigger of a column in `@trigger`. */
  triggerOf = (id: string): GridEditTrigger | undefined => this.args.trigger?.[id]

  <template>
    <@g.Column
      @id="name"
      @label="Name"
      @editor="input"
      @schema={{required}}
      @editMode={{this.mode "name"}}
      @editTrigger={{this.triggerOf "name"}}
    />
    <@g.Column
      @id="qty"
      @label="Qty"
      @editor="number"
      @schema={{aNumber}}
      @parse={{toNumber}}
      @align="end"
      @editMode={{this.mode "qty"}}
      @editTrigger={{this.triggerOf "qty"}}
    />
    <@g.Column
      @id="due"
      @label="Due"
      @editor="date"
      @editMode={{this.mode "due"}}
      @editTrigger={{this.triggerOf "due"}}
    />
    <@g.Column
      @id="status"
      @label="Status"
      @editor="select"
      @options={{STATUSES}}
      @editMode={{this.mode "status"}}
      @editTrigger={{this.triggerOf "status"}}
    />
    <@g.Column
      @id="done"
      @label="Done"
      @editor="checkbox"
      @editMode={{this.mode "done"}}
      @editTrigger={{this.triggerOf "done"}}
    />
    <@g.Column
      @id="code"
      @label="Code"
      @value={{codeOf}}
      @editMode={{this.mode "code"}}
      @editTrigger={{this.triggerOf "code"}}
    />
  </template>
}
