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

`GridHarness.density()`, `regions()`, `live()`, `focusedPart()`, `pressFocused(key)`,
`selectedCellCount()` and `selectedRowIds()` read and drive the grid root: its density, its
toolbar, side bar and status bar regions, its live region and the part with the focus.
`HeaderCellHarness.isFocused()`, `labelText()` and `slotText()` read a header and its blocks.
`CellHarness.isFocused()`, `role()` and `dispatch(type, init)` read a cell and send one DOM
event to it, for example `contextmenu`.

`GridHarness.viewBounds()` and `scrollInline(left)` read and scroll the view of the grid.
`CellHarness.valueNow()` reads a progress bar in a cell, and `clickContent()` clicks the
content of a cell renderer. `GridEditHarness.editorText()`, `focusedEditorControl()` and
`isEditorListOpen()` read the open editor. `focusedName()` gives the name of the element with
the focus in the page. `BoardHarness.markup()`, `isFirstInParent()`, `laneHeading(key)`,
`startDrag(id)`, `endDrag()` and `dragPreview()` read the board and a pointer drag.

`GridHarness.columnLabels()`, `isFirstInParent()`, `isMultiselectable()` and `rootMarkup()` read
a template-form grid. `HeaderCellHarness.name()`, `ariaSort()`, `colSpan()` and
`hasResizeHandle()` read a header, and `GridHarness.header()` also finds a header by its
`data-column-id`. `CellHarness.contentTags()` gives the tags of the elements in a cell.

`GridEditHarness.clickInEditor(name)` also finds an input by the text of its `<label>`, for
example a star of a rating.

`GridEditHarness.editorOptions()` and `isEditorInGrid()` read the open editor. New
`RichSelectHarness` drives the rich select combobox: its list, its options, the active option,
keys, typed text and a click on an option.

`CellHarness.isExpandable()`, `groupLabel()`, `toggleLabel()` and `isToggleExpanded()` read a
group row, a tree row and a detail toggle. `CellHarness.hasNote()`, `isInvalid()`,
`describedBy()`, `descriptions()` and `style(property)` read a cell note, `aria-invalid`, the
`aria-describedby` of a cell and a computed style.

`GridHarness.totalRow()`, `groupHeaderLabels()`, `popup(kind)`, `scrollLeft()`, `rootLayout()`,
`rowInfo(rowIndex)`, `renderedColumnIndexes(rowIndex)` and `overlayMessage()` read the total
row, the group headers, an open tooltip or note, the inline scroll, the grid root, one body row,
the rendered columns and the overlay message. `GridHarness.live()` also gives the name of the
live region. `HeaderCellHarness.colIndex()` and `resizeLabel()` read a header.

`GridHarness.ariaRowCount()`, `cellText(rowIndex, column)`, `busyRows()`, `failedRows()` and
`rowColumnIds(rowIndex)` read a server model that loads and the cells of one row.
`GridHarness.scrollTop()` and `scrollBlock(top)` read and set the vertical scroll.
`CellHarness.rowSpan()`, `colSpan()`, `size()`, `bounds()` and `isLoading()` read a merged
cell and a skeleton cell. `HeaderCellHarness.dragTo(column)` and `dragBy(dx)` drag a header with
the pointer. `ChartHarness.isFirstInParent()` reads where the chart renders.
