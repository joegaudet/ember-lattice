# One grid for every collection

Lattice shows collections of data in Ember: tables, lists, feeds and boards. One engine and one
data source drive all of them. The engine is a port of TanStack Table, with Ember tracking
inside. The goal is the feature set of AG Grid Enterprise, under the MIT license.

The example below shows one data set of 24 orders. Use the switch to show it as a table, a list
or a board. On the board, move a card to a different lane. Then go back to the table. The status
of that order changed too, because the board move is an edit of the data.

<Example @name="start-every-collection" @title="One data set, three views" @fullWidth={{true}} />

## What Lattice gives you

- **Surfaces.** `LatticeGrid`, `LatticeList`, `LatticeBoard` and `LatticeSheet`, a spreadsheet
  with IronCalc formulas and live collaboration. Read [Surfaces](/surfaces/grid.md) and
  [Sheet](/surfaces/sheet.md).
- **Columns in the template.** The block of the grid declares each column. Read
  [Columns](/features/columns.md) and [Rows](/features/rows.md).
- **An engine with the TanStack words.** Column defs, features, row models and state atoms, as
  in TanStack Table v9. Read [Engine API](/features/engine-api.md).
- **Local and server data.** Rows in memory, or rows from a server in blocks, by group or by
  viewport. Read [Row models](/data/row-models.md).
- **One wire protocol.** Servers for Node, Rails and Python answer the same request. Read
  [The protocol](/data/protocol.md).
- **Grid chrome, editing and export.** Filters, menus, a side bar, find, cell editing, undo,
  the clipboard, CSV, XLSX, PDF and charts.
- **Accessibility.** The ARIA grid pattern, one tab stop, and an axe audit at the end of every
  test. Read [Accessibility](/design/accessibility.md).

## Status

Lattice is a preview. The
[parity matrix](/migrate/parity-matrix.md) shows each AG Grid feature and its status in
Lattice: done, partial or planned.

Every example in this guide is a tested example. The guide's test suite renders each one and
uses it as a user does. Each test ends with an axe audit. Open the **Test** tab of an example to
read its test.
