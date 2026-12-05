---
'@ember-lattice/ember': minor
'@ember-lattice/data': minor
'@ember-lattice/state': minor
'@ember-lattice/editing': minor
'@ember-lattice/ui': minor
---

Configure a grid in its template (ADR 0028). `LatticeGrid` takes the rows as `@data` and makes the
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
