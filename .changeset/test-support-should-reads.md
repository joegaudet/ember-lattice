---
'@ember-lattice/test-support': minor
---

New reads for the tests that move onto the harnesses. `GridHarness.renderedRowIds()` gives the
`data-row-id` of each rendered body row, and `GridHarness.columnTexts(column)` gives the text of
each rendered cell in a column, both in the order of `aria-rowindex`. `ListHarness.loadingText()`
gives the text of the loading row of a list, or null.

`BoardHarness.press(...keys)` presses keys on the element with the focus.
`BoardHarness.focusedCard()`, `pickedUpCard()`, `cardIndex(id)`, `liveRegion()` and
`isDragging()` read the state of a keyboard or pointer move.

`ListHarness.press(id, key, modifiers)`, `scrollTo(top)`, `tabStops()`, `focusedItemId()`,
`heldItemIds()`, `isMultiselectable()` and `loadingEdge()` drive and read the keyboard,
the focus and the load state of a list.

`GridHarness.rowCheckbox(rowIndex)` reads the select checkbox of a row,
`GridHarness.focusedCell()` gives the cell with the focus, and `CellHarness.isPinned()` reads
the pinned side of a cell.
