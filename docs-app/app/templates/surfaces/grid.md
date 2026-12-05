# Grid

`LatticeGrid` shows rows in columns. Give it the rows as `@data`, and declare the columns in its
block. It virtualizes the rows and the columns. It uses the WAI-ARIA grid pattern. Use it for
tables and data grids.

<Example @name="surfaces-grid" @title="1,000 orders: sort, pin, select" @fullWidth={{true}} />

The example has 1,000 rows. The grid puts only the rows in view, and a few more, in the DOM.
Click a header to sort. Shift+click a header to add a column to the sort. Press Space on a cell
to select its row.

## Arguments

| Argument          | Meaning                                                                                     |
| ----------------- | ------------------------------------------------------------------------------------------- |
| `@data`           | The rows. The grid makes its table from the declarations of its block.                      |
| `@label`          | Required. The accessible name of the grid.                                                  |
| `@features`       | More engine features, with their row models. Read the list below.                           |
| `@initialState`   | The table state of the first render, for example `{ sorting: [...] }`.                      |
| `@state`          | The controlled table state, by slice. Give `@onStateChange` too.                            |
| `@onStateChange`  | Called with the whole table state after each change of a slice.                             |
| `@tableOptions`   | More table options, for a feature that has no argument.                                     |
| `@getRowId`       | The ID of a data row. Default: the index of the row.                                        |
| `@rowHeight`      | The row height in px. Default: the `--lt-row-height` CSS property.                          |
| `@density`        | `compact`, `normal` or `comfortable`. It sets `data-lt-density`.                            |
| `@overscan`       | The number of rows outside the view on each side. Default: 4.                               |
| `@onCellActivate` | Called on Enter or a double click on a data cell, with `{ row, column }`.                   |
| `@rowModel`       | A row model from `@ember-lattice/data`. Read [Row models](/data/row-models.md).             |
| `@editing`        | An `EditController`. Read [Editing](/features/editing.md).                                  |
| `@stateHost`      | A handle from `LatticeGrid.stateHost()`. It gives app code the table.                       |
| `@find`           | A `FindModel`. Read [Grid UI](/features/grid-ui.md).                                        |
| `@floatingFilter` | A component for the floating filter row.                                                    |
| `@table`          | The engine form: a table from `constructTable`. Read [Engine API](/features/engine-api.md). |

The grid has sizing, resizing, sorting, visibility, order, pinning and row selection. Add other
features in `@features`, for example `columnFilteringFeature` with `createFilteredRowModel()`.

## Blocks

The block of the grid declares the columns:

- `<g.Column>`: one column. Read [Columns](/features/columns.md).
- `<g.ColumnGroup>`: a header over the columns in its block.
- `<g.SelectionColumn>`: a checkbox column for row selection.
- `<g.RowNumberColumn>`: a column with the row number.

The two built-in columns take `@label`, `@size`, `@pinned` and `@hidden`, as `<g.Column>` does.

The grid also has named blocks. `toolbar` goes above the grid, and `statusBar` goes under it.
`sideBar` goes beside the grid. `contextMenu` is for a menu on a right click. Each of the first
three gets the grid API, with its `table`. When the grid has a named block, put the declarations
in the `columns` block:

```hbs
<LatticeGrid @data={{this.orders}} @label='Orders'>
  <:columns as |g|>
    <g.Column @id='customer' @label='Customer' />
  </:columns>
  <:statusBar as |grid|><StatusBar @table={{grid.table}} /></:statusBar>
</LatticeGrid>
```

## Cells

A cell with no block shows one text node. Give `@format` to make the text:

```hbs
<g.Column @id='total' @label='Total' @format={{this.money}} @align='end' />
```

A `<:cell>` block gives the content of each cell. It gets `text`, `value`, `data` (the row of
`@data`), `row`, `column`, `cell` and `state`:

```hbs
<g.Column @id='customer' @label='Customer'>
  <:cell as |c|><a href='/customers/{{c.data.id}}'>{{c.text}}</a></:cell>
</g.Column>
```

A cell can also be a component. Give it as `@cell`. The component gets `@cell`, `@row`,
`@column`, `@value` and `@state`.

The grid reuses row elements when you scroll. Thus cell content has two kinds (`@cellKind`):

- `'full'` (the default for a block or a component). The grid keys the content by its row ID.
  When a different row comes into the slot, the grid makes new content. A `@tracked` field goes
  away when its row leaves the view. To keep state, put it in `state`, the cell state store of
  the grid.
- `'cheap'`. The grid does not key the content. The content gets a different row when its slot
  gets a different row. Use `'cheap'` only for content with no state of its own, for example a
  sparkline.

In development, the grid warns about a column with full cell content. It warns one time, and
only when the table has more than 100,000 rows.

## Size

The grid fills its parent. Give the parent a height with CSS. Above 10M px of rows, the grid
scales the scroll range (ADR 0003). The wheel and the keys still move by the same number of rows.

## Testing

`@ember-lattice/test-support` has `GridHarness`. It reads only the grid DOM and the ARIA
attributes. Thus a test uses the grid as a user does. Read [Installation](/start/installation.md)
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
