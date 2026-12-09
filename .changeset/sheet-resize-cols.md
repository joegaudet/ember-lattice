---
'@ember-lattice/sheet': minor
'@ember-lattice/collab': minor
'@ember-lattice/server': minor
'@ember-lattice/ember': minor
'@ember-lattice/test-support': minor
---

Add live, collaborative column resize to the sheet (ADR 0035).

- `@ember-lattice/sheet`: the `resizeCols` and `resizeRows` ops, `Sheet.colSizes` and `Sheet.rowSizes`, the optional `colSizes` and `rowSizes` of the sheet data of a `WorkbookDoc`, and `SIZE_LIMITS`, `fitSize` and `applySizes`. `LatticeSheet` has a separator on each column header. A drag sends a `resizeCols` op about 10 times each second and one final op. `SheetCollab.apply` gets an optional second argument `{ group }`.
- `@ember-lattice/collab`: the wire ops, and `CollabSession.apply(ops, { group })`: applies in a row with the same group are one undo step.
- `@ember-lattice/server`: the collab server accepts, clamps and stores the two ops.
- `@ember-lattice/ember`: `LatticeGrid` gets `@onColumnResize(columnId, size, phase)`.
- `@ember-lattice/test-support`: `HeaderCellHarness.resizeTo`, `SheetHarness.resizeColumn` and `SheetHarness.columnWidth`.
