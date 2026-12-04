---
'@ember-lattice/core': minor
'@ember-lattice/ember': minor
'@ember-lattice/data': minor
'@ember-lattice/ui': minor
'@ember-lattice/test-support': minor
---

A copy that cannot be wrong (ADR 0028). Ctrl+C, Ctrl+X and the menu Copy use one function,
`planCopy`. A copy is complete, or the grid refuses it: `notLoaded`, `failed`, `tooLarge` (more
cells than `@copyLimit`, default 100,000) or, with `@copyManyRanges="refuse"`, `manyRanges`. A
refused copy writes nothing. The grid announces the reason with the new locale keys
`grid.copy.*` and calls `@onCopyRefused`. With `notLoaded`, the grid calls the new optional
`GridRowModel.loadRange(start, end)`, so the next copy succeeds. The infinite and server row
models have `loadRange`. The menu API gets `tryCopyText`, and `copyText` keeps its 1.0 type. The
harnesses get `GridHarness.tryCopy()` and `GridHarness.liveMessage()`.
