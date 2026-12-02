# Export and Charts

## CSV

`fromTable(table)` reads the visible columns, with their header groups, and the rows in display
order. Each cell has its value and the text that the grid shows. `toCsv` writes the CSV.

<Example @name="export-csv" @title="Export CSV" @fullWidth={{true}} />

```ts
import { download, fromTable, toCsv } from '@ember-lattice/export'

const csv = toCsv(fromTable(table), { delimiter: ',', bom: true })
download(new Blob([csv], { type: 'text/csv' }), 'orders.csv')
```

- The quotes follow RFC 4180.
- `safe` is on by default. It puts `'` before text that starts with `=`, `+`, `-`, `@`, a tab
  or a CR, so a spreadsheet does not run the text as a formula.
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
last value. A sparkline keeps no state, so `cellKind: 'cheap'` is correct.

## Charts

`LatticeChart` draws the rows of a table with `@ember-joinery/chart`. It follows the current
rows of the table: the sort, the filter and the groups.

<Example @name="charts-chart" @title="A chart of the rows" @fullWidth={{true}} />

| Argument    | Effect                                                            |
| ----------- | ----------------------------------------------------------------- |
| `@table`    | The table.                                                        |
| `@columns`  | The IDs of the number columns. Each column is one series.         |
| `@type`     | `line`, `area` or `bar`.                                          |
| `@label`    | The caption and the SVG title. It is necessary.                   |
| `@category` | The column of the x-axis labels. Default: the first other column. |
| `@rowIds`   | Only these rows, for a chart of a selected range.                 |

A chart from a range, with a chart menu in the grid, is not done yet.
