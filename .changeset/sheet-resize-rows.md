---
'@ember-lattice/sheet': minor
'@ember-lattice/ember': minor
'@ember-lattice/core': minor
'@ember-lattice/theme': minor
'@ember-lattice/test-support': minor
---

Add live, collaborative row resize to the sheet (ADR 0035).

- `@ember-lattice/ember`: `LatticeGrid` gets `@rowSizes` (fixed heights by row ID) and `@onRowResize(rowId, size, phase)`. The row number cell gets a horizontal separator: a drag, the arrow keys, and a double click (the default height). Pinned rows, row spans and the scroll range use the row heights.
- `@ember-lattice/sheet`: `LatticeSheet` sends `resizeRows` ops during a row drag, as for columns. The engine watch uses the row heights.
- `@ember-lattice/core`: the locale text `grid.resizeRow`.
- `@ember-lattice/theme`: the style of the row separator.
- `@ember-lattice/test-support`: `SheetHarness.resizeRow`, `rowHeight` and `cellHeight`.
