# @ember-lattice/test-support

## 1.2.0

### Minor Changes

- b4f44dd: `BoardHarness` reads and drives a board with swimlanes. `swimlanes()` and `swimlaneTitle()` read
  the rows. `lane()`, `cardsIn()`, `laneTitle()` and `drag()` take an optional swimlane key.
- ab999fe: `ListHarness.firstVisibleItemId()` gives the ID of the first item in the view of the list. Use
  it to check where a scroll put the list.
- 50820d3: `TimelineHarness` drives a `LatticeTimeline`. It reads the bars, the groups, the links, the ticks
  and the band. It moves the focus with the keys, selects a bar, and scrolls a bar into the view.

### Patch Changes

- 5794e50: The homepage and the docs links are now on https://ember-workbench.dev/.
- ab999fe: `@ember-lattice/test-support` accepts Harnessed 0.11. The range of `@harnessed-ts/core` and
  `@harnessed-ts/dom` is `^0.10.0 || ^0.11.0`, so the harnesses can share the copy of Harnessed
  of an app on 0.10 or on 0.11. The test app and the guide now run on 0.11, and the whole gate
  passes with it. 0.11 adds only new exports to the API that the harnesses use.

## 1.1.1

### Patch Changes

- ae3ec30: Publish through OIDC trusted publishing only, with the Ember Workbench release kit. Each version from this release on has npm provenance.

## 1.1.0

### Minor Changes

- f931851: `LatticeChart` has a template form (ADR 0028, FR-11). The block declares the chart:
  `<c.Category @column>` gives the column of the x-axis labels, and each
  `<c.Series @column @label @color>` gives one series, in template order. `@label` sets the series
  name, and `@color` sets its color. The declarations render no element. `@columns` and
  `@category` stay for the engine form. A chart with `@columns` and `<c.Series>`, or with
  `@category` and `<c.Category>`, fails.

  `ChartHarness.seriesColors()` reads the computed color of each series: the fill of a bar or an
  area, and the stroke of a line.

  `LatticeChart` takes `@data`: plain rows, in place of `@table`. Each declared column reads the
  key of its ID. `<c.Category>` takes `@label`.

## 1.0.0

### Major Changes

- 7ce4af2: Lattice 1.0: one grid for every collection in Ember. Lists, feeds, tables, boards and
  spreadsheets come from one headless engine, a port of TanStack Table. It has 80 of the 81
  AG Grid features in the parity matrix; the external filter runs after grouping. The release has the client row models, the Lattice wire protocol with servers for Node,
  Rails and Python, an IronCalc spreadsheet with live collaboration, themes, test harnesses, Jig
  stories and Marquetry catalog entries.
