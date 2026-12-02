# Editing

## Cell editing

Make an `EditController` and give it to the grid as `@editing`. Give each editable column an
`editor` in `meta.lattice`: a Formwright control name (`input`, `number`, `date`, `select`,
`checkbox`) or a component.

<Example @name="editing-cells" @title="Edit, undo, redo and ranges" @fullWidth={{true}} />

| Key                    | Action                                         |
| ---------------------- | ---------------------------------------------- |
| Enter or F2            | Open the editor on the active cell.            |
| A printable key        | Open the editor. The key replaces the value.   |
| Enter (in the editor)  | Save. The active cell moves down.              |
| Tab (in the editor)    | Save. The active cell moves to the inline end. |
| Escape (in the editor) | Cancel. The focus goes back to the cell.       |
| Shift+arrows           | Extend the range.                              |
| Ctrl+C, Ctrl+X, Ctrl+V | Copy, cut and paste the ranges as TSV.         |
| Ctrl+Z                 | Undo.                                          |
| Ctrl+Shift+Z or Ctrl+Y | Redo.                                          |

- The editor is in an overlay above the cell, outside `role="grid"`.
- The save is optimistic. The cell shows the new value at once. When the save fails, the value
  goes back, and the edit has no undo step.
- `schema` in `meta.lattice` validates each value: a typed value, a paste and a fill. Give a
  Standard Schema, for example a Zod schema.
- `parse` makes a value from the text of a key or a paste.

With a data source from `@ember-lattice/data`, give its `mutate` in place of `onCellEdit`. The
controller sends one `update` op for each value.

## Ranges, the clipboard and the fill handle

Add `cellSelectionFeature` to the table. A press on a cell selects it. Shift and a press extend
the range. Ctrl and a press add a range. Drag the fill handle at the corner of a range to fill
the next cells with the series.

`rangeSummary(table)` gives the `count`, `numericCount`, `sum` and `average` of the selected
cells. The example shows it above the grid.

## Batch edit

Give `batch: true`. Each edit is staged: the cell shows the new value and has `data-dirty`.
`dirtyCount` is the number of staged values. Call `commitAll()` to save all of them, or
`discard()` to drop them.

<Example @name="editing-batch" @title="Batch edit" @fullWidth={{true}} />

## Full-row edit and popup edit

Give `rowEdit: true` to the controller. Enter or F2 opens one control over each editable cell of
the row. Tab and Shift+Tab move between the fields. Enter validates all fields, and saves the
changed values as one undo step. Escape cancels all fields.

<Example @name="editing-row" @title="Full-row edit" @fullWidth={{true}} />

For popup edit, give `editMode: 'popup'` in `meta.lattice` of a column. The editor then opens
under the cell, not over it.

After each save, the controller puts a message in `message`, for example `Saved Customer`. The
live region of the grid reads it.

## Not done yet

- The enum and money editors, and a rich select.
- The fill handle with a `@rowModel`.
- A row edit that saves when the focus leaves the row.
