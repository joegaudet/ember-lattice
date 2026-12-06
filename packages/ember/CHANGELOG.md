# @ember-lattice/ember

## 1.1.1

### Patch Changes

- ae3ec30: Publish through OIDC trusted publishing only, with the Ember Workbench release kit. Each version from this release on has npm provenance.
- Updated dependencies [ae3ec30]
  - @ember-lattice/core@1.1.1
  - @ember-lattice/data@1.1.1
  - @ember-lattice/virtual@1.1.1

## 1.1.0

### Minor Changes

- f931851: `LatticeBoard` has a template form (ADR 0028, FR-10). With no `@lanes`, the block declares the
  lanes and the card: one `<b.Lane @key @label>` for each lane, in template order, and
  `<b.Card as |item|>` for the content of each card. An optional `<:header as |lane|>` block in a
  lane replaces the label and the count in the lane title. `@label` of a lane is the lane name:
  the title, the name of the lane listbox and the text of the announcements. A lane in an
  `{{#if}}` block takes its place in the template.

  The engine form does not change: with `@lanes` and `@laneLabel`, the block is the content of
  each card. `@getItemId` is now optional. The default is the `id` key of the item, as text.

  The package also exports `DeclarationRegistry`, the registry of the declarations of the
  template form, for the other Lattice packages.

- f931851: Configure a grid in its template (ADR 0028). `LatticeGrid` takes the rows as `@data` and makes the
  table from the declarations in its block: `g.Column`, `g.ColumnGroup`, `g.SelectionColumn` and
  `g.RowNumberColumn`. A column takes `<:cell>`, `<:header>`, `<:headerEnd>` and `<:editor>` blocks.
  The grid also takes `@features`, `@initialState`, `@state`, `@onStateChange` and `@tableOptions`.

  - `<:toolbar>`, `<:statusBar>` and `<:sideBar>` get the table and the grid root.
  - `@rowModel` takes a function that makes the model from the table of the grid:
    `ServerRowModel.forGrid({ source })`. The pivot columns of the server row model go after the
    declared columns.
  - `persistGridState` takes the `@stateHost` handle and waits for the table of the grid.
  - The chrome blocks and the `@stateHost` handle give the table as `GridEngineTable`, the engine
    table type. The components of `@ember-lattice/ui` and `persistGridState` take it.
  - `GridRowModel<T>` has the row type, and `forGrid` of each row model keeps the row type of its
    source. The grid gets its row type from `@rowModel`, as it does from `@data`.
  - The grid disconnects a row model that it made from a `@rowModel` function: when the grid goes,
    or when a new function replaces the model.
  - `g.SelectionColumn` and `g.RowNumberColumn` take `@pinned` and `@hidden`.
  - The editing args (`@editor`, `@editable`, `@schema`, `@parse`, `@options`) and the filter arg
    (`@filter`) are args of `g.Column`.

  `@table` and `constructTable` stay. Nothing is removed or deprecated.

### Patch Changes

- f931851: A scroll restyles fewer elements. The theme wrapped the text of a measured row
  (`@rowHeight="auto"`) by a rule on the `style` attribute of the row. The grid writes that attribute
  on each scroll, so the browser restyled each cell of each row on each scroll. The grid now sets
  `data-measured` on a measured row, and the theme selects the row by that attribute. A `<:cell>`
  block of the template form keeps the anchor element of its slot, so a scroll adds no anchor
  element. A full cell still renders its block again for a new row. Update `@ember-lattice/theme` and
  `@ember-lattice/ember` together: the new theme needs `data-measured` from the grid.
- Updated dependencies [f931851]
  - @ember-lattice/data@1.1.0
  - @ember-lattice/core@1.1.0
  - @ember-lattice/virtual@1.1.0

## 1.0.0

### Major Changes

- 7ce4af2: Lattice 1.0: one grid for every collection in Ember. Lists, feeds, tables, boards and
  spreadsheets come from one headless engine, a port of TanStack Table. It has 80 of the 81
  AG Grid features in the parity matrix; the external filter runs after grouping. The release has the client row models, the Lattice wire protocol with servers for Node,
  Rails and Python, an IronCalc spreadsheet with live collaboration, themes, test harnesses, Jig
  stories and Marquetry catalog entries.

### Patch Changes

- Updated dependencies [7ce4af2]
  - @ember-lattice/core@1.0.0
  - @ember-lattice/data@1.0.0
  - @ember-lattice/virtual@1.0.0
