---
'@ember-lattice/theme': patch
'@ember-lattice/test-support': patch
---

Grid: a range drag selects no page text.

- `@ember-lattice/theme`: a body cell with `aria-selected` (a grid with cell ranges) and each
  header cell have `user-select: none`. Thus a cell drag, a Shift+click, a row number drag, a
  header drag and a fill handle drag select no page text. An input in these cells and the cell
  editor keep their text selection. In a grid with no cell ranges, the body cells do not change.
- `@ember-lattice/test-support`: `GridEditHarness` has `dragRange`, `pageSelectionText` and
  `editorControlStyle`.
