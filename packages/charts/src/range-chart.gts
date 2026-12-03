// Chart a range: a chart of the selected cells of a grid. The rows of the range are the points.
// The number columns of the range are the series, and the first other column is the x-axis.
// An app opens it from a context menu item (the `export` block of `GridContextMenu`).
import Component from '@glimmer/component'
import is from '@sindresorhus/is'
import type { GridRange } from '@ember-lattice/ember'
import LatticeChart from './lattice-chart.gts'
import type { ChartColumn, ChartTable, LatticeChartType } from './lattice-chart.gts'

/** A table with the parts that a range needs: the cell selection and the pinned column order. */
export interface ChartRangeTable extends ChartTable {
  getCellSelectionBounds?(): ReadonlyArray<GridRange>
  getStartVisibleLeafColumns?(): ReadonlyArray<ChartColumn>
  getCenterVisibleLeafColumns?(): ReadonlyArray<ChartColumn>
  getEndVisibleLeafColumns?(): ReadonlyArray<ChartColumn>
}

export interface RangeChartArgs {
  rowIds: string[]
  columns: string[]
  category: string | undefined
}

/** The columns in the order of the grid: start pinned, center, end pinned. */
function displayColumns(table: ChartRangeTable): ReadonlyArray<ChartColumn> {
  const center =
    table.getCenterVisibleLeafColumns?.() ??
    table.getVisibleLeafColumns?.() ??
    table.getAllLeafColumns()
  return [
    ...(table.getStartVisibleLeafColumns?.() ?? []),
    ...center,
    ...(table.getEndVisibleLeafColumns?.() ?? []),
  ]
}

/** The `LatticeChart` args of a range: its row IDs, its number columns and its category. */
export function rangeChartArgs(table: ChartRangeTable, range: GridRange): RangeChartArgs {
  const rows = table.getRowModel().rows.slice(range.minRowIndex, range.maxRowIndex + 1)
  const ids = displayColumns(table)
    .slice(range.minColumnIndex, range.maxColumnIndex + 1)
    .map(c => c.id)
  // A column is a series when its values in the range are numbers (blanks are allowed).
  const isNumber = (id: string) =>
    rows.some(r => is.number(r.getValue(id))) &&
    rows.every(r => is.number(r.getValue(id)) || is.nullOrUndefined(r.getValue(id)))
  return {
    rowIds: rows.map(r => r.id),
    columns: ids.filter(isNumber),
    category: ids.find(id => !isNumber(id)),
  }
}

export interface RangeChartSignature {
  Args: {
    table: ChartRangeTable
    type: LatticeChartType
    label: string
    /** The range. Default: the last range of the table cell selection. */
    range?: GridRange
  }
  Element: HTMLElement
}

export class RangeChart extends Component<RangeChartSignature> {
  get range(): GridRange | undefined {
    return this.args.range ?? this.args.table.getCellSelectionBounds?.().at(-1)
  }

  get chart(): RangeChartArgs | undefined {
    const range = this.range
    return range ? rangeChartArgs(this.args.table, range) : undefined
  }

  <template>
    {{#if this.chart}}
      <LatticeChart
        @table={{@table}}
        @columns={{this.chart.columns}}
        @rowIds={{this.chart.rowIds}}
        @category={{this.chart.category}}
        @type={{@type}}
        @label={{@label}}
        ...attributes
      />
    {{/if}}
  </template>
}
