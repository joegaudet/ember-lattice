---
'@ember-lattice/ember': minor
---

Range extend with a row model (ADR 0031). With `@rowModel`, Shift+click and Shift+arrows extend
the cell range from its anchor, also across rows that are not loaded, and a pointer drag moves the
focus corner. The skeleton cells of a range have `aria-selected`. A copy of the range is refused
until its rows load (ADR 0028).
