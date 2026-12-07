# Engine API

The guide shows the template form. The grid gets `@data`, and its block declares the columns.
The grid then makes the table. In the engine form, the app makes the table with
`constructTable` from `@ember-lattice/core`. Then the app gives the table to a surface as
`@table`. The two forms make the same column defs.

## When to use the engine form

Use the template form for most grids. Use the engine form in these cases:

- **Generated columns.** Code makes the columns at run time. Two examples are `autoColumns` with
  your own column types, and a client pivot (`pivotView`). A template cannot declare a column
  that it does not know.
- **One table for two surfaces.** A grid and a list show the same rows, with one sort and one
  filter.
- **The Marquetry catalog.** A model streams a JSON spec, and the catalog makes the table from
  the spec. Read [the Marquetry reference](/reference/marquetry.md).

Some generated columns do not need the engine form. A grid with `@data` and no declarations
makes one column for each key of its first 10 rows. The server row model adds its pivot result
columns to the table of the grid.

## One table, two surfaces

In the example, the app makes one table. The grid and the list both get it as `@table`. Click
the Customer header. The grid sorts the table, and the list shows the same order.

<Example @name="features-engine-api" @title="A grid and a list share one table" @fullWidth={{true}} />

Make the table with `constructTable`. Put the options of the grid for a column in
`meta.lattice`:

```ts
import {
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFns,
  tableFeatures,
} from '@ember-lattice/core'

const table = constructTable({
  features: tableFeatures({
    coreReactivityFeature: emberReactivityBindings(),
    rowSortingFeature,
    sortedRowModel: createSortedRowModel(),
    sortFns,
  }),
  data: orders,
  getRowId: order => String(order.id),
  columns: [
    { id: 'customer', accessorKey: 'customer', header: 'Customer' },
    { id: 'total', accessorKey: 'total', header: 'Total', meta: { lattice: { format: money } } },
  ],
})
```

```hbs
<LatticeGrid @table={{this.table}} @label='Orders' />
<LatticeList @table={{this.table}} @label='Orders by the sort of the grid' as |row|>
  <a href='#order-{{row.original.id}}'>{{row.original.customer}}</a>
</LatticeList>
```

- Give the table `coreReactivityFeature: emberReactivityBindings()`. Ember then tracks the table
  state.
- The table has only the features that you give it. The default features of the grid do not
  apply. To use them, spread `DEFAULT_GRID_FEATURES` from `@ember-lattice/ember` into
  `tableFeatures`.
- Give `@table` or `@data`. Do not give the two: the grid asserts this.
- `@features`, `@initialState`, `@state`, `@onStateChange` and `@tableOptions` are for the
  template form. In the engine form, give these values to `constructTable`.
- To show new rows, call `table.setOptions(old => ({ ...old, data: rows }))`.
- The engine sorts and resizes each column by default. In the template form, a column sorts
  only with `@sortable` and resizes only with `@resizable`.

## Column args and column def keys

Each arg of `<g.Column>` gives one key of the column def. An arg that you do not give is not in
the def.

| Arg of `<g.Column>`                                                         | Key of the column def                                                                                                |
| --------------------------------------------------------------------------- | -------------------------------------------------------------------------------------------------------------------- |
| `@id`                                                                       | `id`                                                                                                                 |
| `@label`                                                                    | `header`                                                                                                             |
| `@field`                                                                    | `accessorKey`. Default: `@id`.                                                                                       |
| `@value`                                                                    | `accessorFn`, in place of `accessorKey`                                                                              |
| `@size`, `@minSize`, `@maxSize`, `@flex`                                    | The same names                                                                                                       |
| `@sortable`                                                                 | `enableSorting`. Default: `false`.                                                                                   |
| `@resizable`                                                                | `enableResizing`. Default: `false`.                                                                                  |
| `@sortFn`, `@filterFn`                                                      | The same names                                                                                                       |
| `@hideable`                                                                 | `enableHiding`                                                                                                       |
| `@pinnable`                                                                 | `enablePinning`                                                                                                      |
| `@filterable`                                                               | `enableColumnFilter`                                                                                                 |
| `@groupable`                                                                | `enableGrouping`                                                                                                     |
| `@aggregate`                                                                | `aggregationFn`                                                                                                      |
| `@type`                                                                     | `meta.columnType`                                                                                                    |
| `@format`, `@align`, `@tooltip`, `@cell`, `@headerLabel`                    | `meta.lattice`, with the same names                                                                                  |
| `@editMode`, `@editTrigger`, `@rowDrag`, `@cellDescription`, `@cellInvalid` | `meta.lattice`, with the same names                                                                                  |
| `@headerEnd`                                                                | `meta.lattice.header`                                                                                                |
| `@cellKind`                                                                 | `meta.lattice.cellKind`                                                                                              |
| `@editor`, `@editable`, `@schema`, `@parse`, `@options`                     | `meta.lattice`, with the same names (`@ember-lattice/editing`)                                                       |
| `@search`, `@optionComponent`                                               | `meta.lattice`, with the same names (`@ember-lattice/editing`)                                                       |
| `@filter`, `@onRename`                                                      | `meta.latticeUi`, with the same names (`@ember-lattice/ui`)                                                          |
| `@meta`                                                                     | More keys of `meta`                                                                                                  |
| `@columnDef`                                                                | More options of the column def. The args win.                                                                        |
| `@pinned`                                                                   | Not in the def: `columnPinning` in the initial state                                                                 |
| `@hidden`                                                                   | Not in the def: `columnVisibility` in the initial state                                                              |
| The `<:cell>`, `<:header>`, `<:headerEnd>` and `<:editor>` blocks           | `meta.lattice.cellBlock`, `headerBlock`, `headerEndBlock` and `editorBlock`. Only the template form renders a block. |

The other declarations also give column defs:

| Declaration                  | Column def                                          |
| ---------------------------- | --------------------------------------------------- |
| `<g.ColumnGroup @id @label>` | A def with `columns`: the declarations in its block |
| `<g.SelectionColumn>`        | `selectionColumn()`, with the locale of the grid    |
| `<g.RowNumberColumn>`        | `rowNumberColumn()`, with the locale of the grid    |

## The column def of a declaration

`columnDefOf(args, blocks)` from `@ember-lattice/ember` gives the column def of one declaration.
It is a pure function. Use it when app code needs the def of a declared column, for example to
make the same column in the engine form:

```ts
import { columnDefOf } from '@ember-lattice/ember'

const noBlocks = { cell: false, header: false, headerEnd: false }
const total = columnDefOf(
  { id: 'total', label: 'Total', sortable: true, format: money, align: 'end' },
  noBlocks,
)
// { id: 'total', header: 'Total', accessorKey: 'total', enableSorting: true,
//   enableResizing: false, meta: { lattice: { format: money, align: 'end' } } }
```

Give `false` for each block in the engine form. A column with a block flag needs the block of a
declaration.
