# @ember-lattice/test-support

Part of [Lattice](https://joegaudet.com/ember-lattice/). Not released yet.

Test harnesses for the Lattice grid, built on [harnessed](https://joegaudet.com/harnessed/).
A test uses the harness to drive the grid as a person does. The harness reads only the grid DOM
and the ARIA attributes, not Lattice internals.

## Use it in an Ember rendering test

Install the harnessed driver and the QUnit checks in the app:

```bash
pnpm add -D @ember-lattice/test-support @harnessed-ts/ember @harnessed-ts/qunit
```

Call `install(QUnit)` from `@harnessed-ts/qunit` one time, in `tests/test-helper.ts`. Then
find the grid by its accessible name (`@label`):

```ts
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'

test('it sorts by total', async function (assert) {
  await render(<template><LatticeGrid @table={{table}} @label="Orders" /></template>)
  const grid = GridHarness.named(ember(), 'Orders')

  await grid.header('Total').toggleSort()
  assert.strictEqual(await grid.header('Total').sort(), 'ascending')
  await assert.harness(grid.cell(0, 'total')).readsAs('10')
  await a11yAudit()
})
```

The package is compiled. Your app does not need a decorator plugin for it.

## API

`GridHarness`:

| Member                          | Result                                                                                        |
| ------------------------------- | --------------------------------------------------------------------------------------------- |
| `GridHarness.named(env, label)` | The grid with this `aria-label`.                                                              |
| `rowCount()`                    | The number of data rows: `aria-rowcount` minus the header rows.                               |
| `columnCount()`                 | `aria-colcount`.                                                                              |
| `renderedRowIndexes()`          | The `aria-rowindex` of each rendered body row, in ascending order.                            |
| `headers()`                     | All column headers, also group headers, in DOM order. Use `count`, `nth`, `map`.              |
| `header(name)`                  | The column header with this label text.                                                       |
| `cell(rowIndex, column)`        | The body cell. `rowIndex` is the 0-based data row. `column` is a column ID or a header label. |
| `activeCell()`                  | `{ rowIndex, column }` of the cell with `tabindex=0`, or `null`.                              |
| `scrollToRow(rowIndex)`         | Scrolls the row to the top and waits until it renders.                                        |
| `press(key, modifiers?)`        | Presses a key on the active cell. `modifiers` is `{ ctrlKey, shiftKey, altKey, metaKey }`.    |

`HeaderCellHarness`: `text()`, `sort()`, `toggleSort()`, `width()`, `resizeBy(dx)`,
`isPinned()`.

`CellHarness`: `text()`, `focus()`, `isActive()`, `isSelected()`, `click()`, `doubleClick()`.

A cell or a header finds its element again on each call. Thus it stays correct when the grid
recycles its rows. When the row of a cell is not rendered, the cell is absent:
`await assert.harness(grid.cell(5000, 'name')).isAbsent()`.

## Limits

- `scrollToRow`, `resizeBy`, `doubleClick` and `press` with modifiers need an in-page driver
  (`@harnessed-ts/ember` or `@harnessed-ts/dom`). The harnessed `Query` API has no scroll,
  pointer drag, double click or modifier keys. All other members work with every driver.
- `width()` reads the `inline-size` of the inline style. The test container scale does not
  change it.
- `resizeBy(dx)` sends `pointerdown`, `pointermove` and `pointerup` on the resize handle.
  `dx` is in CSS px of the viewport.
