# Custom editors

A task tracker with 12 tasks. Click a cell to edit it. Each editor and each cell is a Joinery
component. The status and the owner use a combobox. The other components are a tag input with
chips, a star rating, a calendar and a progress bar.

<Example @name="demos-custom-editors" @title="Click a cell to edit it" @fullWidth={{true}} />

| Key or action     | Result                                                       |
| ----------------- | ------------------------------------------------------------ |
| A click on a cell | Open the editor of the cell (`@editTrigger='singleClick'`).  |
| Enter             | In a list, pick the item. Else save, and go to the next row. |
| Tab               | Save, and go to the next cell.                               |
| Escape            | In an open list, close the list. Else cancel the edit.       |
| A click outside   | Save (`@stopEditingWhenCellsLoseFocus`).                     |

## How it works

An editor is a component. Give it as `editor` in `meta.lattice`. The grid gives it these args:

- `@id`: put it on the real input. The grid moves the focus to the element with this ID. When
  that element cannot take the focus (a fieldset), the focus goes to its checked item or first
  control.
- `@label`: the accessible name of the editor, the column header.
- `@value` and `@onChange`: the value in the editor, and the function that changes it.
- `@invalid`: true when the value is not valid.

Type the component with `CustomEditorSignature` from `@ember-lattice/editing`.

```gts
const StatusEditor: TOC<CustomEditorSignature> = <template>
  <Combobox @items={{STATUSES}} @value={{@value}} @onValueChange={{@onChange}} as |c|>
    <c.Input id={{@id}} aria-label={{@label}} aria-invalid={{if @invalid 'true'}} />
    <c.Content>
      <c.List as |item|>
        <c.Item @value={{item}}>{{item}}</c.Item>
      </c.List>
    </c.Content>
  </Combobox>
</template>

const columns = [
  {
    id: 'status',
    accessorKey: 'status',
    header: 'Status',
    meta: { lattice: { editor: StatusEditor, cell: StatusCell } },
  },
]
```

```hbs
<LatticeGrid
  @table={{this.table}}
  @label='Tasks'
  @editing={{this.editing}}
  @editTrigger='singleClick'
  @stopEditingWhenCellsLoseFocus={{true}}
/>
```

- A key that the editor uses is not a grid key. The combobox uses Enter to pick an item, and
  Escape to close its list. The grid saves or cancels only on the next key.
- An editor with `editMode: 'popup'` in `meta.lattice` opens under the cell. It can be larger
  than the cell, as the calendar and the tag input are. When it does not fit under the cell, it
  opens over the cell or moves up into the view.
- A popover of a Joinery component stays in the editor. Thus a click in the popover does not end
  the edit.
- `cell` in `meta.lattice` is the component that shows the value. It gets `@value`, which is the
  new value at once, also while the save waits.
- `editTrigger` in `meta.lattice` changes the trigger of one column. The values are
  `singleClick`, `doubleClick` or `none` (only Enter, F2 and a typed key).
