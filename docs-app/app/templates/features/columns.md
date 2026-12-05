# Columns

## Column defs

A column def is a plain object, as in TanStack Table v9. Give each column an `id`, a `header`,
and an `accessorKey` or an `accessorFn`:

```ts
const columns = [
  { id: 'id', accessorKey: 'id', header: 'Order', size: 80 },
  { id: 'name', accessorFn: order => `${order.first} ${order.last}`, header: 'Name' },
]
```

Put the grid options of a column in `meta.lattice`: `format`, `align`, `cell` and `cellKind`.
The `header` option is a component in the header cell, after the label. The `headerLabel` option
is a component in place of the label text, for example an editable header. Other packages add
their own keys: `editor` (editing) and `latticeUi.filter` (the filter UI).

## Types

Lattice uses the TanStack type for a column: `ColumnDef<typeof features, Row>`. The type checks
the accessor, the sort function names and the filter function names against your features. To
add your own keys to `ColumnMeta` or `TableMeta`, use a `declare module` augmentation. The
README of `@ember-lattice/core` shows how.

`@ember-lattice/column-types` has built-in column types, for example money, percent and enum.
Each type has a format, a parse and a default filter. `columnType(type, def)` sets
`meta.columnType`, and the grid shows `type.format(value, @locale)` in each cell of the column.
`meta.lattice.format` overrides the type format. Without `@locale`, the grid uses the owner
locale of `setLatticeLocale`.

```hbs
<LatticeGrid @table={{this.table}} @label='Orders' @locale='de-DE' />
```

## Columns from the data

A table with `columns: []` gets one column for each key of its first 10 rows, after the first
render. To choose the types, make the columns yourself with `autoColumns`:

```ts
import { autoColumns } from '@ember-lattice/ember'
import { numberType, textType } from '@ember-lattice/column-types'

const columns = autoColumns(rows, { types: [numberType, textType] })
```

## Header groups, pinning and sizes

A column def with `columns` gives a group header row. Pinned columns stay at the inline start or
the inline end when the grid scrolls. Drag the separator at the end of a header to resize its
column. You can also focus the separator and press ArrowLeft or ArrowRight (10 px).

<Example @name="columns-groups-pinning" @title="Header groups, pinned columns and resize" @fullWidth={{true}} />

- Pinning: add `columnPinningFeature`. The state is `columnPinning: { start: [...], end: [...] }`.
  In RTL, the start is on the right. The grid uses one scroll container with
  `position: sticky` (ADR 0004).
- Sizes: add `columnSizingFeature`. Give `size`, `minSize` and `maxSize` in px.
- Resize: add `columnResizingFeature`. The grid shows a resize handle only with this feature.
- Flex: give a column `flex` (a share, for example `1` or `2`). The flex columns share the width
  that the other columns leave. The grid sets their sizes again when its width changes, and when
  it gets a new `@table`. A resize of a flex column takes it out of flex only in its own table.
- Auto-size: double-click the separator to size a column to its content.
  `handle.autoSizeColumns()` (from `LatticeGrid.stateHost()`, given to `@stateHost`) sizes all
  columns. Only the rendered rows and columns count.

## Visibility and order

Visibility and order are table state. Change them with the column and table API. The grid shows
only the visible columns, in the column order.

<Example @name="columns-visibility-order" @title="Hide columns and change the order" @fullWidth={{true}} />

- Visibility: add `columnVisibilityFeature`. Call `column.toggleVisibility(false)`.
- Order: add `columnOrderingFeature`. Call `table.setColumnOrder(ids)`, or drag a header to a
  different header.

The columns panel of `@ember-lattice/ui` gives the user a tree of the columns, with a checkbox
for each one. Read [Grid UI](/features/grid-ui.md).

## Aligned grids

Grids with the same `@aligned` handle have the same horizontal scroll, and the same column
sizes, order and visibility. Use this alignment for a totals grid under a main grid:

```hbs
<LatticeGrid @table={{this.orders}} @label='Orders' @aligned={{this.alignment}} />
<LatticeGrid @table={{this.totals}} @label='Totals' @aligned={{this.alignment}} />
```

Make the handle with `LatticeGrid.alignment()`. The grids align only the column IDs that both
tables have.
