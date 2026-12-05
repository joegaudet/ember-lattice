// The Lattice bench scenarios for bench/run.mjs (ADR 0008). The page sets
// `window.__latticeBench`; `run(name)` renders the scenario grid and does its work.
//
// - first-render-50k: make a 50k x 20 table (client row model) and render it.
// - scroll-1m: render a 1M x 200 table with 20 component columns, then 50 viewport jumps.
// - sort-100k: render a 100k x 20 table, then sort a column (a header click).
// The 1M and 100k tables are made when the page loads, so `run` does not time the data. The
// first render of their grid is in the time.
//
// The page has two forms (NFR-2 of the template form PRD). `/bench` runs the engine form: a table
// from `makeTable` in `@table`. `/bench?form=template` runs the template form: the rows in `@data`
// and one `<g.Column>` for each column, with a `<:cell>` block in place of each cell component.
// In the template form, the page makes the rows and the columns of the 1M and 100k scenarios when
// it loads. The grid makes its table in the timed render.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { renderSettled } from '@ember/renderer'
import type Owner from '@ember/owner'
import { LatticeGrid } from '@ember-lattice/ember'
import type { LatticeColumnMeta } from '@ember-lattice/ember'
import { badgeClasses } from '@ember-joinery/ember'
import { BadgeCell } from '../grid/demo-grid.gts'
import { demoColumns, demoRowId, demoRows, makeTable } from '../grid/fixtures.ts'
import type { DemoColumn, DemoRow, DemoTable } from '../grid/fixtures.ts'

export const SCENARIOS = ['first-render-50k', 'scroll-1m', 'sort-100k'] as const
type Scenario = (typeof SCENARIOS)[number]

/** The engine form (`@table`) or the template form (`@data` and `<g.Column>`). */
export type BenchForm = 'engine' | 'template'

/** The form of the page from its query string: `?form=template`, else the engine form. */
export const benchForm = (search: string): BenchForm =>
  new URLSearchParams(search).get('form') === 'template' ? 'template' : 'engine'

export interface LatticeBench {
  scenarios: ReadonlyArray<Scenario>
  form: BenchForm
  run(name: Scenario): Promise<void>
}

declare global {
  interface Window {
    __latticeBench?: LatticeBench
  }
}

const JUMPS = 50

// The columns with a cell component (engine form) or a cell block (template form) in scroll-1m.
const FIRST_BLOCK = 1
const LAST_BLOCK = 20

// The classes of BadgeCell, made one time, so a cell block and BadgeCell cost the same.
const BADGE = badgeClasses({ variant: 'secondary' })

const componentColumns = () => {
  const lattice: Record<number, LatticeColumnMeta> = {}
  for (let col = FIRST_BLOCK; col <= LAST_BLOCK; col++) lattice[col] = { cell: BadgeCell }
  return lattice
}

/** A column of the template form: `block` gives it a `<:cell>` block. */
interface BenchColumn extends DemoColumn {
  block: boolean
}

/** The grid of a scenario in the template form. */
interface BenchGrid {
  data: DemoRow[]
  columns: BenchColumn[]
}

const benchColumns = (count: number, blocks: boolean): BenchColumn[] =>
  demoColumns(count).map((column, col) => ({
    ...column,
    block: blocks && col >= FIRST_BLOCK && col <= LAST_BLOCK,
  }))

/** Wait for the render, then force the layout, so the time includes both. */
async function painted() {
  await renderSettled()
  void document.body.offsetHeight
}

interface BenchPageSignature {
  Args: {
    /** The form of the grids. Default: the engine form. */
    form?: BenchForm
  }
}

export default class BenchPage extends Component<BenchPageSignature> {
  /** The grid of the engine form. */
  @tracked table: DemoTable | null = null
  /** The grid of the template form. */
  @tracked grid: BenchGrid | null = null

  readonly form: BenchForm = this.args.form ?? 'engine'
  private readonly engine = this.form === 'engine'

  // The data of the 1M and 100k scenarios, in the form of the page.
  private scrollTable = this.engine
    ? makeTable({ rowCount: 1_000_000, colCount: 200, lattice: componentColumns() })
    : null
  private sortTable = this.engine ? makeTable({ rowCount: 100_000, colCount: 20 }) : null
  private scrollGrid: BenchGrid = this.engine
    ? { data: [], columns: [] }
    : { data: demoRows(1_000_000), columns: benchColumns(200, true) }
  private sortGrid: BenchGrid = this.engine
    ? { data: [], columns: [] }
    : { data: demoRows(100_000), columns: benchColumns(20, false) }

  constructor(owner: Owner, args: BenchPageSignature['Args']) {
    super(owner, args)
    window.__latticeBench = { scenarios: SCENARIOS, form: this.form, run: this.run }
  }

  willDestroy() {
    super.willDestroy()
    delete window.__latticeBench
  }

  /** Shows the grid of a scenario: the table in the engine form, else the grid. */
  private show(table: () => DemoTable | null, grid: () => BenchGrid) {
    if (this.engine) this.table = table()
    else this.grid = grid()
  }

  run = async (name: Scenario) => {
    switch (name) {
      case 'first-render-50k':
        this.show(
          () => makeTable({ rowCount: 50_000, colCount: 20 }),
          () => ({ data: demoRows(50_000), columns: benchColumns(20, false) }),
        )
        await painted()
        return
      case 'scroll-1m': {
        this.show(
          () => this.scrollTable,
          () => this.scrollGrid,
        )
        await painted()
        const scroller = document.querySelector<HTMLElement>('.lt-scroller')
        if (!scroller) throw new Error('bench: no .lt-scroller')
        for (let jump = 1; jump <= JUMPS; jump++) {
          scroller.scrollTop = jump * scroller.clientHeight
          scroller.dispatchEvent(new Event('scroll'))
          await painted()
        }
        return
      }
      case 'sort-100k': {
        this.show(
          () => this.sortTable,
          () => this.sortGrid,
        )
        await painted()
        const header = document.querySelector<HTMLElement>('.lt-header-cell[data-column-id="c1"]')
        if (!header) throw new Error('bench: no header for c1')
        header.click()
        await painted()
        return
      }
    }
  }

  <template>
    <div style="block-size: 600px; inline-size: 1000px">
      {{#if this.table}}
        <LatticeGrid @table={{this.table}} @label="Bench" @rowHeight={{32}} />
      {{else if this.grid}}
        {{! The engine columns are 100 px wide and sort with "basic": the template columns too. }}
        <LatticeGrid
          @data={{this.grid.data}}
          @getRowId={{demoRowId}}
          @label="Bench"
          @rowHeight={{32}}
          as |g|
        >
          {{#each this.grid.columns as |col|}}
            {{#if col.block}}
              <g.Column
                @id={{col.id}}
                @label={{col.label}}
                @value={{col.value}}
                @size={{100}}
                @sortable={{true}}
                @sortFn="basic"
              >
                <:cell as |c|><span
                    class="demo-badge {{BADGE}}"
                    data-slot="badge"
                  >{{c.text}}</span></:cell>
              </g.Column>
            {{else}}
              <g.Column
                @id={{col.id}}
                @label={{col.label}}
                @value={{col.value}}
                @size={{100}}
                @sortable={{true}}
                @sortFn="basic"
              />
            {{/if}}
          {{/each}}
        </LatticeGrid>
      {{/if}}
    </div>
  </template>
}
