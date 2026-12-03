# Grid

`LatticeGrid` shows a table from `@ember-lattice/core`. It virtualizes the rows and the columns,
and it uses the WAI-ARIA grid pattern. Use it for tables and data grids.

<Example @name="surfaces-grid" @title="1,000 orders: sort, pin, select" @fullWidth={{true}} />

The example has 1,000 rows. The grid puts only the rows in view, and a few more, in the DOM.
Click a header to sort. Shift+click a header to add a column to the sort. Press Space on a cell
to select its row.

## Arguments

| Argument          | Meaning                                                                         |
| ----------------- | ------------------------------------------------------------------------------- |
| `@table`          | Required. A table from `constructTable`.                                        |
| `@label`          | Required. The accessible name of the grid.                                      |
| `@rowHeight`      | The row height in px. Default: the `--lt-row-height` CSS property.              |
| `@density`        | `compact`, `normal` or `comfortable`. It sets `data-lt-density`.                |
| `@overscan`       | The number of rows outside the view on each side. Default: 4.                   |
| `@getRowId`       | The ID of a row. Default: the table row ID.                                     |
| `@onCellActivate` | Called on Enter or a double click on a data cell, with `{ row, column }`.       |
| `@rowModel`       | A row model from `@ember-lattice/data`. Read [Row models](/data/row-models.md). |
| `@editing`        | An `EditController`. Read [Editing](/features/editing.md).                      |
| `@stateHost`      | A handle from `LatticeGrid.stateHost()`, for the scroll and the active cell.    |
| `@find`           | A `FindModel`. Read [Grid UI](/features/grid-ui.md).                            |
| `@floatingFilter` | A component for the floating filter row.                                        |

The grid also has two named blocks: `sideBar`, for a side bar beside the grid, and
`contextMenu`, for a menu on a right click.

## Cells

A cell with no component shows one text node. Give `meta.lattice.format` to make the text:

```ts
{ id: 'total', accessorKey: 'total', header: 'Total',
  meta: { lattice: { format: value => `$${value}`, align: 'end' } } }
```

A cell can also be a component. Give `meta.lattice.cell`. The component gets `@cell`, `@row`,
`@column`, `@value` and `@state`.

The grid reuses row elements when you scroll. Thus a component cell has two kinds:

- `'full'` (the default for a component). The grid keys the component by its row ID. When a
  different row comes into the slot, the grid makes a new component. A `@tracked` field goes
  away when its row leaves the view. Keep state that must stay in `@state`, the cell state
  store of the grid.
- `'cheap'`. The grid does not key the component. The component gets a different row when its
  slot gets a different row. Use `'cheap'` only for a component with no state of its own, for
  example a sparkline.

In development, the grid warns one time when a table has more than 100,000 rows and a column
has a full cell component.

## Size

The grid fills its parent. Give the parent a height with CSS. Above 10M px of rows, the grid
scales the scroll range (ADR 0003). The wheel and the keys still move by the same number of rows.

## Testing

`@ember-lattice/test-support` has `GridHarness`. It reads only the grid DOM and the ARIA
attributes, so a test works the grid as a user does. Read [Installation](/start/installation.md)
to set up the harnesses. This is a part of the guide's test of the example above
(`docs-app/tests/examples/surfaces-grid-test.gts`):

```ts
import { ember } from '@harnessed-ts/ember'
import { GridHarness } from '@ember-lattice/test-support'

const grid = GridHarness.named(ember(), 'Orders')
await grid.header('Total').toggleSort()
assert.strictEqual(await grid.header('Total').sort(), 'descending')
await assert.harness(grid.cell(0, 'total')).readsAs('$519')
```
