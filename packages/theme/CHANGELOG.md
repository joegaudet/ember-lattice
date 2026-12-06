# @ember-lattice/theme

## 1.1.1

### Patch Changes

- ae3ec30: Publish through OIDC trusted publishing only, with the Ember Workbench release kit. Each version from this release on has npm provenance.

## 1.1.0

### Patch Changes

- f931851: A scroll restyles fewer elements. The theme wrapped the text of a measured row
  (`@rowHeight="auto"`) by a rule on the `style` attribute of the row. The grid writes that attribute
  on each scroll, so the browser restyled each cell of each row on each scroll. The grid now sets
  `data-measured` on a measured row, and the theme selects the row by that attribute. A `<:cell>`
  block of the template form keeps the anchor element of its slot, so a scroll adds no anchor
  element. A full cell still renders its block again for a new row. Update `@ember-lattice/theme` and
  `@ember-lattice/ember` together: the new theme needs `data-measured` from the grid.

## 1.0.0

### Major Changes

- 7ce4af2: Lattice 1.0: one grid for every collection in Ember. Lists, feeds, tables, boards and
  spreadsheets come from one headless engine, a port of TanStack Table. It has 80 of the 81
  AG Grid features in the parity matrix; the external filter runs after grouping. The release has the client row models, the Lattice wire protocol with servers for Node,
  Rails and Python, an IronCalc spreadsheet with live collaboration, themes, test harnesses, Jig
  stories and Marquetry catalog entries.
