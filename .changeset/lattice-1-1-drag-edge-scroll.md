---
'@ember-lattice/virtual': minor
'@ember-lattice/ember': minor
'@ember-lattice/test-support': minor
---

Scroll at the edge during a drag (ADR 0029). A range drag, the fill handle, a row drag and a
column move scroll the grid while the pointer stays at an edge or outside the grid. The range
grows to the cell at the edge, also in RTL. `edgeScrollDelta` in `@ember-lattice/virtual` gives
the step of one frame. New harness methods: `GridHarness.dragRange` and `GridHarness.dragRow`,
and `GridEditHarness.dragFillTo`.
