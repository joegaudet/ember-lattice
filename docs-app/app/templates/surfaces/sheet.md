# Sheet

The `Sheet` surface is a spreadsheet: A1 headers, a formula bar, sheet tabs, frozen panes and a
fill handle. **It is not released yet.** It is part of milestone M10.

These parts exist now:

- `@ember-lattice/sheet`: the model. It has sparse cells, references by ID, number formats,
  merges, conditional formats, data validation, notes and named ranges.
- `@ember-lattice/formula`: the formula seam. It parses A1 and R1C1 references, and it stores
  each reference by row, column and sheet ID. A reference stays correct when rows and columns
  move.
- `@ember-lattice/formula-ironcalc`: the IronCalc engine, in WebAssembly. ADR 0006 has the
  results: 176 of 178 common functions, and 99.81% of 71,661 formula cells match Excel.
- `@ember-lattice/collab`: the op log client, presence and cursors, for a shared sheet.

The surface itself, its examples and its guide page come with the release.
