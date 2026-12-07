---
'@ember-lattice/test-support': patch
---

New reads for the tests that move onto the harnesses. `GridHarness.renderedRowIds()` gives the
`data-row-id` of each rendered body row, and `GridHarness.columnTexts(column)` gives the text of
each rendered cell in a column, both in the order of `aria-rowindex`. `ListHarness.loadingText()`
gives the text of the loading row of a list, or null.
