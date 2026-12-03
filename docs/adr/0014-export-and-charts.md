# ADR 0014: Export and charts (milestone M8)

Status: proposed, 2026-12-01.

## Context

Decision 27 puts export and charts in 1.0. Plan section 8.5 makes IronCalc the first choice for
XLSX, and asks for CSV for all surfaces. Spike S9 asks for a PDF writer without a heavy
dependency: `pdf-lib` (MIT), loaded on demand. ADR 0006 loads `@ironcalc/wasm-xlsx` only for
import and export, because only that build has `toXlsx` and `fromXlsx`. `@ironcalc/wasm` 0.9.1
does not have them.

## Decision

1. **One model for all writers.** `ExportSheet` holds the leaf columns, the header group rows,
   the rows in display order with a group level, and an optional totals row. Each cell has a
   value and the text that the grid shows. `fromTable` makes the model from a table through a
   structural type, so `@ember-lattice/export` imports nothing from core or Ember.
2. **CSV follows RFC 4180, and is safe by default.** The `safe` option puts `'` before text that
   starts with `=`, `+`, `-`, `@`, a tab or a CR (CSV injection). Number cells do not change.
3. **XLSX: the app gives the IronCalc module.** `toXlsx(sheet, ironcalc)` takes the loaded
   `@ironcalc/wasm-xlsx` module. The export package does not bundle or load the 2.5 MB engine.
   Text cells start with `'` in `setUserInput`, so IronCalc keeps them as text.
4. **PDF uses the standard fonts.** `toPdf` loads `pdf-lib` with a dynamic import. The header
   rows repeat on each page. A table that is wider than the page shrinks in proportion.
5. **Sparklines are plain SVG.** They do not use `@ember-joinery/chart`, because a grid can show
   1,000 of them. Each has `role="img"` and a label with the minimum, the maximum and the last
   value.
6. **`LatticeChart` uses `@ember-joinery/chart`.** It reads the current rows of the table, or
   a range of row ids.

## Evidence

- Vitest, `packages/export/tests`: 15 tests. CSV (5, with a fast-check round trip), `fromTable`
  (4), XLSX (3, read back with `fromXlsx`), PDF (3, read back with pdf-lib).
- QUnit, `test-app/tests/charts` (filter `Charts`): 9 tests, each with an axe audit. They include
  a real grouped table with a `sum` aggregation into `fromTable`, and `download` in Chrome.
- 1,000 line sparklines of 20 points: 72 ms to render and lay out (Chrome 158, Apple M4).

## Limits

- XLSX: IronCalc 0.9.1 has no row outline API. Group rows are bold, but the file does not keep
  the group levels. The writer uses the `en` locale and UTC.
- XLSX: the IronCalc column width unit is the pixel. The writer gives the grid width.
- PDF: the standard Helvetica font has WinAnsi letters only. Other letters become `?`. A Unicode
  font needs `@pdf-lib/fontkit` and an embedded font file.
- PDF: a column that is too narrow for one letter and an ellipsis shows no text.
- `fromTable` with `visibleOnly: false` gives no header group rows.
