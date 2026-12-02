# Rows

## Sort and filter

Add `rowSortingFeature` with a sorted row model, and `columnFilteringFeature` with a filtered
row model. Give each column a `sortFn` and a `filterFn` by name.

<Example @name="rows-sort-filter" @title="Sort by region, filter by customer" @fullWidth={{true}} />

- A click on a header sorts by that column. Shift+click adds the column to the sort. Enter on a
  focused header also sorts.
- A number column sorts descending first. A text column sorts ascending first.
- Each header has `aria-sort`.
- `column.setFilterValue(value)` sets the filter of a column. The filter UIs of
  `@ember-lattice/ui` write it for you. Read [Grid UI](/features/grid-ui.md).

## External filter and notes

`@externalFilter` is a function of a row. The grid shows only the rows that give `true`. When
the function reads tracked state, the grid filters again when the state changes:

```hbs
<LatticeGrid @table={{this.table}} @label='Orders' @externalFilter={{this.isOpen}} />
```

The filter runs after the engine groups the rows, so a group row keeps its count. Pinned rows
always show.

`@notes` is an object with `noteAt(rowId, columnId)`. A cell with a note has a mark in its
corner. Hover or focus shows the note under the cell, outside the grid, with
`role="note"`.

## Selection

Add `rowSelectionFeature` and put `selectionColumn()` first in the columns. The selection is
table state: `rowSelection`, a map of row IDs.

<Example @name="rows-selection" @title="Row selection" @fullWidth={{true}} />

| Key         | Action                             |
| ----------- | ---------------------------------- |
| Space       | Toggle the row of the active cell. |
| Shift+Space | Select the row.                    |
| Ctrl+A      | Select all rows.                   |

Each selected row has `aria-selected="true"`.

## Groups, aggregates and expanded rows

A row model from `@ember-lattice/data` groups and aggregates the rows. The grid then is a
`treegrid`: each group row has `aria-level` and `aria-expanded`, and a toggle button. A group
row loads its rows only when it opens. Here, the rows are in memory, behind the same interface
as a server:

<Example @name="rows-grouping" @title="Orders by region, with sums" @fullWidth={{true}} />

- Put the table in manual mode: `manualGrouping: true`. The row model does the work.
- Give the grouping as table state: `initialState: { grouping: ['region'] }`.
- Give the aggregates to the row model: `aggregate: [{ column: 'total', fn: 'sum' }]`. The sum
  shows in the column of the group row. The row model also has the grand total.
- Add `rowExpandingFeature` to keep the open groups in the table state.

The engine also groups and aggregates rows on the client (`createGroupedRowModel`,
`rowAggregationFeature`). The Grid does not show client groups as a treegrid yet. Use the server
row model over `arrayDataSource` for groups in the Grid today, as in the example.

## Pagination

Add `rowPaginationFeature` and `createPaginatedRowModel()`. The Grid shows the rows of the
current page. [Migrate from Joinery data-table](/migrate/joinery-data-table.md) has an example.
For big sets, use virtual scroll or the infinite row model in place of pages.
