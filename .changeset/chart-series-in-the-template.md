---
'@ember-lattice/charts': minor
'@ember-lattice/test-support': minor
---

`LatticeChart` has a template form (ADR 0028, FR-11). The block declares the chart:
`<c.Category @column>` gives the column of the x-axis labels, and each
`<c.Series @column @label @color>` gives one series, in template order. `@label` sets the series
name, and `@color` sets its color. The declarations render no element. `@columns` and
`@category` stay for the engine form. A chart with `@columns` and `<c.Series>`, or with
`@category` and `<c.Category>`, fails.

`ChartHarness.seriesColors()` reads the computed color of each series: the fill of a bar or an
area, and the stroke of a line.

`LatticeChart` takes `@data`: plain rows, in place of `@table`. Each declared column reads the
key of its ID. `<c.Category>` takes `@label`.
