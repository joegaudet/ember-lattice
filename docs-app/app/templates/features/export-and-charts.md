# Export and Charts

## CSV

`fromTable(table)` reads the visible columns, with their header groups, and the rows in display
order. Each cell has its value and the text that the grid shows. `toCsv` writes the CSV. To get
the table of a grid, give the grid a handle from `LatticeGrid.stateHost()` as `@stateHost`. Then
read `handle.table`.

<Example @name="export-csv" @title="Export CSV" @fullWidth={{true}} />

```ts
import { download, fromTable, toCsv } from '@ember-lattice/export'

// The handle has the table after the first render of the grid.
const table = this.grid.table
if (table) {
  const csv = toCsv(fromTable(table), { delimiter: ',', bom: true })
  download(new Blob([csv], { type: 'text/csv' }), 'orders.csv')
}
```

- The quotes follow RFC 4180.
- `safe` is on by default. It puts `'` before text that starts with `=`, `+`, `-`, `@`, a tab
  or a CR. So a spreadsheet does not run the text as a formula.
- `fromTable` options: `visibleOnly` (default `true`), `selectedOnly`, `formatted` (default
  `true`) and `totals`.

## XLSX

`toXlsx(sheet, ironcalc)` writes the file through IronCalc. Load `@ironcalc/wasm-xlsx` when the
user asks for the file, because the engine is 2.5 MB:

```ts
const ironcalc = await import('@ironcalc/wasm-xlsx')
await ironcalc.default()
download(new Blob([toXlsx(fromTable(table), ironcalc)]), 'orders.xlsx')
```

Header groups become merged cells. The header rows are frozen. Numbers, booleans and dates are
typed cells. IronCalc 0.9.1 has no row outline, so the file does not keep the group levels.

## PDF

`toPdf(sheet, { pageSize, orientation, title })` writes a paged table with pdf-lib, which loads
at the first call. The header rows repeat on each page. The standard Helvetica font has WinAnsi
letters only: other letters (for example CJK) become `?`.

## Sparklines

`LineSparkline`, `AreaSparkline`, `ColumnSparkline` and `BarSparkline` are cell components. The
cell value is an array of numbers.

<Example @name="charts-sparklines" @title="Sparkline cells" @fullWidth={{true}} />

Each sparkline is an SVG with `role="img"`. Its label tells the minimum, the maximum and the
last value. Give a sparkline as `@cell` of a column. A sparkline keeps no state, so
`@cellKind='cheap'` is correct.

## Charts

`LatticeChart` draws rows with `@ember-joinery/chart`. `@data` gives plain rows. `@table` gives
the rows of a table, for example the table of a grid. The chart then follows the current rows of
the table: the sort, the filter and the groups.

Declare the chart in its block. `<c.Category>` gives the column of the x-axis labels. Each
`<c.Series>` gives one series, in template order. The declarations render no element.

<Example @name="charts-chart" @title="A chart of the rows" @fullWidth={{true}} />

| Declaration            | Effect                                                         |
| ---------------------- | -------------------------------------------------------------- |
| `<c.Category @column>` | The column of the x-axis labels. Default: the first other one. |
| `<c.Category @label>`  | The category name. Default: the column header.                 |
| `<c.Series @column>`   | One series: the ID of a number column.                         |
| `<c.Series @label>`    | The series name. Default: the column header.                   |
| `<c.Series @color>`    | The series color, a CSS color. Default: `var(--chart-<n>)`.    |

- A series in an `{{#if}}` block shows in its place in the template.
- Two series of the same column are an error.

| Argument    | Effect                                            |
| ----------- | ------------------------------------------------- |
| `@data`     | The rows. Each column reads the key of its ID.    |
| `@table`    | A table. Do not also give `@data`.                |
| `@type`     | `line`, `area` or `bar`.                          |
| `@label`    | The caption and the SVG title. It is necessary.   |
| `@rowIds`   | Only these rows, for a chart of a selected range. |
| `@columns`  | The engine form: the IDs of the series columns.   |
| `@category` | The engine form: the column of the x-axis labels. |

The caption names the figure. The SVG description tells the chart type, the series, the category
and the number of points. A data table that only screen readers get holds each value. The
locale keys `charts.chart.*` give this text.

### Series from arguments

When code makes the list of series, give `@columns` in place of the `<c.Series>` declarations.
Each column is one series. The column header of the table names the series, and the place of
the series gives its color. `@category` gives the x-axis column. Do not give `@columns` with
`<c.Series>`, or `@category` with `<c.Category>`. [The engine API](/features/engine-api.md)
shows how to make a table in code.

### Chart a range

`RangeChart` draws the selected cells of the grid. Its rows are the rows of the range. Its number
columns are the series, and its first other column gives the x-axis labels. By default it reads
the last range of the table (`cellSelectionFeature`). `@range` gives another range.
`rangeChartArgs(table, range)` gives the `LatticeChart` args of a range.

Open it from an item in the `export` block of `GridContextMenu`:

```gts
<LatticeGrid @table={{table}} @label="Sales">
  <:contextMenu as |menu|>
    <GridContextMenu @menu={{menu}}>
      <:export as |m|><m.Item @onSelect={{this.openChart}}>Chart range</m.Item></:export>
    </GridContextMenu>
  </:contextMenu>
</LatticeGrid>
{{#if this.chartOpen}}
  <RangeChart @table={{table}} @type="bar" @label="Sales of the range" />
{{/if}}
```

With `@rowModel`, the grid keeps its range in the grid. The table does not have it. `RangeChart` then
needs `@range`, and the grid does not give it yet.

## Testing

`@ember-lattice/test-support` has `ChartHarness` and `SparklineHarness`. `ChartHarness` finds a
chart, or the chart of a `RangeChart`, by its `@label`. It reads the caption, the title, the
description, the axis labels and the series. `series()`, `categories()` and `values()` read the
data table of the chart. `seriesColors()` reads the computed color of each series.
`SparklineHarness` reads the name and the marks of a sparkline.

```ts
import { ember } from '@harnessed-ts/ember'
import { ChartHarness, SparklineHarness } from '@ember-lattice/test-support'

const chart = ChartHarness.named(ember(), 'Sales by month')
assert.deepEqual(await chart.xTicks(), ['Jan', 'Feb', 'Mar'])
assert.strictEqual(await chart.seriesCount('line'), 2)

const trend = SparklineHarness.inCell(ember(), 'Sales', 0, 'trend')
assert.strictEqual(await trend.label(), 'Trend: minimum 1, maximum 9, last 5')
```
