---
'@ember-lattice/ember': minor
'@ember-lattice/data': minor
'@ember-lattice/ui': minor
'@ember-lattice/core': minor
'@ember-lattice/test-support': minor
---

A copy that cannot be wrong (ADR 0028). Ctrl+C, Ctrl+X and the menu Copy copy all the cells of
the ranges, or the grid refuses the copy with a reason: `notLoaded`, `failed`, `tooLarge` or
`manyRanges`. A refusal writes nothing, is announced with new locale text (`grid.copy.*`) and
calls `@onCopyRefused`. New grid args: `@copyLimit` (default 100,000 cells),
`@refuseManyRanges` (default false: the 1.0 behavior) and `@onCopyRefused`. The `contextMenu`
block gets `tryCopyText`; `copyText` keeps its 1.0 type. `GridRowModel.loadRange` is new, and the
infinite and server row models have it. `GridHarness.copy()` and `GridHarness.liveMessage()` are
new, and a clipboard result has `refused`.
