// An integrated chart: the rows of a Lattice table, drawn by @ember-joinery/chart.
import Component from '@glimmer/component'
import { getOwner } from '@ember/owner'
import { guidFor } from '@ember/object/internals'
import { htmlSafe } from '@ember/template'
import is from '@sindresorhus/is'
import { latticeLocale } from '@ember-lattice/core'
import type { LatticeLocaleTextOverride } from '@ember-lattice/core'
import { ChartContainer } from '@ember-joinery/chart'
import type { ChartConfig } from '@ember-joinery/chart'

/** The parts of a `@ember-lattice/core` table that the chart reads. */
export interface ChartColumn {
  id: string
  columnDef: { header?: unknown }
}

export interface ChartRow {
  id: string
  getValue(columnId: string): unknown
}

export interface ChartTable {
  getRowModel(): { rows: ReadonlyArray<ChartRow> }
  getAllLeafColumns(): ReadonlyArray<ChartColumn>
  getVisibleLeafColumns?(): ReadonlyArray<ChartColumn>
}

export type LatticeChartType = 'line' | 'area' | 'bar'

export interface LatticeChartSignature {
  Args: {
    table: ChartTable
    /** The ids of the number columns: one series for each. */
    columns: ReadonlyArray<string>
    type: LatticeChartType
    /** The chart's name: the caption and the SVG title. */
    label: string
    /** The column of the x-axis labels. Default: the first visible column not in `columns`. */
    category?: string
    /** A selected range: only these rows, in table order. Default: all the current rows. */
    rowIds?: ReadonlyArray<string>
    /** Locale text that replaces the owner text for this chart. */
    localeText?: LatticeLocaleTextOverride
    /** The locale of the description and the numbers. Default: the owner locale. */
    locale?: string
  }
  Element: HTMLElement
}

/** The data key of the x-axis labels. A column id cannot start with `__lattice`. */
const CATEGORY = '__lattice_category'

/** The data table is for screen readers only: it is not visible. */
const HIDDEN = htmlSafe(
  'position: absolute; inline-size: 1px; block-size: 1px; overflow: hidden; clip-path: inset(50%); white-space: nowrap',
)

export default class LatticeChart extends Component<LatticeChartSignature> {
  CATEGORY = CATEGORY
  HIDDEN = HIDDEN
  captionId = `${guidFor(this)}-caption`

  get l() {
    return latticeLocale(getOwner(this), this.args.localeText, this.args.locale)
  }

  /** The header text of a column, or its id. */
  headerOf = (id: string) => {
    const header = this.args.table.getAllLeafColumns().find(c => c.id === id)?.columnDef.header
    return is.string(header) ? header : id
  }

  get seriesNames(): string[] {
    return this.args.columns.map(this.headerOf)
  }

  get categoryName(): string {
    const category = this.category
    return category ? this.headerOf(category) : this.l.t('charts.chart.category')
  }

  /** The SVG `<desc>`: the kind, the series, the category and the number of points. */
  get description(): string {
    const l = this.l
    return l.t('charts.chart.description', {
      type: l.t(`charts.chart.${this.args.type}`),
      series: new Intl.ListFormat(l.locale, { type: 'conjunction' }).format(this.seriesNames),
      category: this.categoryName,
      points: l.plural('charts.chart.points', this.data.length),
    })
  }

  /** The rows of the data table: the category, then a text for each series. */
  get tableRows(): { category: string; values: string[] }[] {
    const number = new Intl.NumberFormat(this.l.locale)
    return this.data.map(datum => ({
      category: String(datum[CATEGORY]),
      values: this.args.columns.map(id => {
        const value = datum[id]
        return is.number(value) ? number.format(value) : ''
      }),
    }))
  }

  get columns() {
    const table = this.args.table
    return table.getVisibleLeafColumns?.() ?? table.getAllLeafColumns()
  }

  get category() {
    return this.args.category ?? this.columns.find(c => !this.args.columns.includes(c.id))?.id
  }

  get config(): ChartConfig {
    const headers = new Map(this.args.table.getAllLeafColumns().map(c => [c.id, c.columnDef]))
    return Object.fromEntries(
      this.args.columns.map((id, i) => {
        const header = headers.get(id)?.header
        return [
          id,
          { label: is.string(header) ? header : id, color: `var(--chart-${(i % 5) + 1})` },
        ]
      }),
    )
  }

  get series() {
    return this.args.columns.map(key => ({ key, color: `var(--color-${key})` }))
  }

  get data() {
    const ids = this.args.rowIds ? new Set(this.args.rowIds) : undefined
    const category = this.category
    return this.args.table
      .getRowModel()
      .rows.filter(row => !ids || ids.has(row.id))
      .map(row => {
        const datum: Record<string, unknown> = {
          [CATEGORY]: category ? String(row.getValue(category) ?? '') : row.id,
        }
        for (const id of this.args.columns) {
          const value = row.getValue(id)
          datum[id] = is.number(value) ? value : null
        }
        return datum
      })
  }

  get isBar() {
    return this.args.type === 'bar'
  }

  get isArea() {
    return this.args.type === 'area'
  }

  <template>
    <figure class='lt-chart' aria-labelledby={{this.captionId}} ...attributes>
      <figcaption class='lt-chart-caption' id={{this.captionId}}>{{@label}}</figcaption>
      <ChartContainer @config={{this.config}} as |chart|>
        {{#if this.isBar}}
          <chart.BarChart @data={{this.data}} @title={{@label}} @desc={{this.description}} as |c|>
            <c.CartesianGrid @vertical={{false}} />
            <c.XAxis @dataKey={{this.CATEGORY}} />
            <c.YAxis />
            <c.ChartTooltip />
            {{#each this.series as |s|}}
              <c.Bar @dataKey={{s.key}} @fill={{s.color}} />
            {{/each}}
          </chart.BarChart>
        {{else if this.isArea}}
          <chart.AreaChart @data={{this.data}} @title={{@label}} @desc={{this.description}} as |c|>
            <c.CartesianGrid @vertical={{false}} />
            <c.XAxis @dataKey={{this.CATEGORY}} />
            <c.YAxis />
            <c.ChartTooltip />
            {{#each this.series as |s|}}
              <c.Area @dataKey={{s.key}} @fill={{s.color}} @stroke={{s.color}} />
            {{/each}}
          </chart.AreaChart>
        {{else}}
          <chart.LineChart @data={{this.data}} @title={{@label}} @desc={{this.description}} as |c|>
            <c.CartesianGrid @vertical={{false}} />
            <c.XAxis @dataKey={{this.CATEGORY}} />
            <c.YAxis />
            <c.ChartTooltip />
            {{#each this.series as |s|}}
              <c.Line @dataKey={{s.key}} @stroke={{s.color}} />
            {{/each}}
          </chart.LineChart>
        {{/if}}
      </ChartContainer>
      <table class='lt-chart-data' style={{this.HIDDEN}}>
        <caption>{{@label}}</caption>
        <thead>
          <tr>
            <th scope='col'>{{this.categoryName}}</th>
            {{#each this.seriesNames as |name|}}
              <th scope='col'>{{name}}</th>
            {{/each}}
          </tr>
        </thead>
        <tbody>
          {{#each this.tableRows as |row|}}
            <tr>
              <th scope='row'>{{row.category}}</th>
              {{#each row.values as |value|}}
                <td>{{value}}</td>
              {{/each}}
            </tr>
          {{/each}}
        </tbody>
      </table>
    </figure>
  </template>
}
