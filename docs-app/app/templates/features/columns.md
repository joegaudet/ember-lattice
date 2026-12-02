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

Put the grid options of a column in `meta.lattice`: `format`, `align`, `cell`, `cellKind` and
`header` (a component in the header cell, after the label). Other packages add their own keys:
`editor` (editing) and `latticeUi.filter` (the filter UI).

## Types

Lattice uses the TanStack type for a column: `ColumnDef<typeof features, Row>`. The type checks
the accessor, the sort function names and the filter function names against your features. To
add your own keys to `ColumnMeta` or `TableMeta`, use a `declare module` augmentation. The
README of `@ember-lattice/core` shows how.

The built-in column types of the plan (money, percent, enum and others, with a format, a parse
and a default filter) are not done yet. Today, give `format` and `sortFn` on each column.

## Header groups, pinning and sizes

A column def with `columns` gives a group header row. Pinned columns stay at the inline start or
the inline end when the grid scrolls. Drag the separator at the end of a header to resize its
column, or focus the separator and press ArrowLeft or ArrowRight (10 px).

<Example @name="columns-groups-pinning" @title="Header groups, pinned columns and resize" @fullWidth={{true}} />

- Pinning: add `columnPinningFeature`. The state is `columnPinning: { start: [...], end: [...] }`.
  In RTL, the start is on the right. The grid uses one scroll container with
  `position: sticky` (ADR 0004).
- Sizes: add `columnSizingFeature`. Give `size`, `minSize` and `maxSize` in px.
- Resize: add `columnResizingFeature`. The grid shows a resize handle only with this feature.

## Visibility and order

Visibility and order are table state. Change them with the column and table API. The grid shows
only the visible columns, in the column order.

<Example @name="columns-visibility-order" @title="Hide columns and change the order" @fullWidth={{true}} />

- Visibility: add `columnVisibilityFeature`. Call `column.toggleVisibility(false)`.
- Order: add `columnOrderingFeature`. Call `table.setColumnOrder(ids)`, or drag a header to a
  different header.

The columns panel of `@ember-lattice/ui` gives the user a tree of the columns, with a checkbox
for each one. Read [Grid UI](/features/grid-ui.md).

## Not done yet

Auto-size from the content, flex widths, column spanning in the body, and calculated columns
are planned. Read the [parity matrix](/migrate/parity-matrix.md).
