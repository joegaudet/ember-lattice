# @ember-lattice/ember

Lattice surfaces for Ember: Grid, List, Board and Sheet. Milestone M2 ships the Grid.

Part of [Lattice](https://joegaudet.com/ember-lattice/). Not released yet.

## The Grid

`LatticeGrid` renders a table from `@ember-lattice/core`. It virtualizes the rows and the
columns, and it uses the ARIA grid pattern. The contract is in `docs/prd/2026-12-01-m2-grid-contract/index.html`.

```gts
import {
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSelectionFeature,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnPinningFeature,
  columnResizingFeature,
  columnSizingFeature,
  rowSelectionFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

const table = constructTable({
  features,
  data: orders,
  columns: [
    selectionColumn(),
    { id: 'id', accessorKey: 'id', header: 'Order', meta: { lattice: { align: 'end' } } },
    { id: 'customer', accessorKey: 'customer', header: 'Customer' },
  ],
})

<template>
  <LatticeGrid @table={{table}} @label='Orders' @rowHeight={{32}} @overscan={{4}} />
</template>
```

### Arguments

- `@table` (required): a table from `constructTable`.
- `@label` (required): the accessible name of the grid.
- `@rowHeight`: the row height in px. When you do not give it, the grid reads the
  `--lt-row-height` CSS property, so the density presets of the theme work.
- `@overscan`: the number of rows outside the view on each side. Default: 4.
- `@getRowId`: the ID of a row. Default: the table row ID.
- `@onCellActivate`: the grid calls it on Enter or a double click on a data cell, with
  `{ row, column }`.
- `@rowModel`: a row model from `@ember-lattice/data` (infinite, cursor, server or viewport).
  The grid then shows the rows of the model, not `table.getRowModel()`. Rows that are not
  loaded show as skeleton rows. Contract: `docs/prd/2026-12-01-m2-grid-contract/index.html`, section 7.
- `@stateHost`: a handle from `LatticeGrid.stateHost()`. The grid saves and restores the
  scroll offset and the active cell through it. Give the same handle to
  `persistGridState({ host })`. Make it before the grid renders (ADR 0011).

### Size

The theme gives `.lt-grid-root` and `.lt-grid` a `block-size` of `100%`. The root must have a
parent with a height, or the grid has no height and cannot virtualize. Give the parent a
height with CSS, or set `block-size` on `.lt-grid-root`. Load the styles of
`@ember-lattice/theme`: the grid needs them for its layout.

### Features

The grid uses each table feature that the table has. A table without a feature does not show
that feature.

- Sorting (`rowSortingFeature`): click a header. Shift+click adds a column to the sort. Enter
  on a header also sorts.
- Column resizing (`columnResizingFeature` and `columnSizingFeature`): the grid shows a
  resize handle only when the table has `columnResizingFeature`. Drag the separator at the
  end of a header, or focus it and push ArrowLeft or ArrowRight (10 px).
- Column order (`columnOrderingFeature`): drag a header to a different header.
- Pinning (`columnPinningFeature`): pinned columns stay at the inline start or the inline end.
- Visibility (`columnVisibilityFeature`): the grid shows only the visible columns.
- Row selection (`rowSelectionFeature`): add `selectionColumn()` to the columns. Space
  toggles the row, Shift+Space selects it, and Ctrl+A selects all rows.
- Header groups: a column def with `columns` gives a group header row.

### Column options

Put the grid options of a column in `meta.lattice`:

- `cell`: a component. It gets `@cell`, `@row`, `@column`, `@value` and `@state`.
- `cellKind`: `'full'` (the default for a component) or `'cheap'`.
- `format`: a function that gives the text of a cell with no component.
- `align`: `'start'`, `'end'` or `'center'`.

### Cell state

The grid reuses row elements when you scroll (row slots). A `'full'` cell component is
keyed by its row ID, so the grid makes a new component when a different row comes into the
slot. Thus a `@tracked` field in a full cell goes away when its row leaves the view. Keep
state that must stay in `@state`, the `cell.state` store of the grid:

```gts
class Expand extends Component<LatticeCellSignature> {
  get open() {
    return this.args.state.get('open') === true
  }
  toggle = () => this.args.state.set('open', !this.open)
}
```

In development, the grid warns once (`ember-lattice.full-cells`) when the table has more than
100,000 rows and a column has a `cell` component with `cellKind` not set to `'cheap'`. Each
new row in view then makes new components. The warning does nothing in production builds.

A `'cheap'` cell component is not keyed: it gets a different row when its slot gets a
different row. Use `'cheap'` only for a component with no state of its own.

### Keyboard

The grid has one tab stop: the active cell. The arrow keys, Home, End, Ctrl+Home, Ctrl+End,
PageUp and PageDown move the active cell. In RTL, ArrowLeft and ArrowRight swap. The active
row stays in the DOM when you scroll it out of the view, so it keeps the focus.

### Large lists

Above 10M px of rows, the grid scales the scroll range (ADR 0003). The wheel and the keys
still move by the same number of rows.

## List and Board

- `LatticeList`: a virtual list with measured heights. See `src/list/README.md`.
- `LatticeBoard`: items in lanes. See `src/board/README.md`.
