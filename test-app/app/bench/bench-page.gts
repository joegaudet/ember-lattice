// The Lattice bench scenarios for bench/run.mjs (ADR 0008). The page sets
// `window.__latticeBench`; `run(name)` renders the scenario grid and does its work.
//
// - first-render-50k: make a 50k x 20 table (client row model) and render it.
// - scroll-1m: render a 1M x 200 table with 20 component columns, then 50 viewport jumps.
// - sort-100k: render a 100k x 20 table, then sort a column (a header click).
// The 1M and 100k tables are made when the page loads, so `run` does not time the data. The
// first render of their grid is in the time.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { renderSettled } from '@ember/renderer'
import type Owner from '@ember/owner'
import { LatticeGrid } from '@ember-lattice/ember'
import type { LatticeColumnMeta } from '@ember-lattice/ember'
import { BadgeCell } from '../grid/demo-grid.gts'
import { makeTable } from '../grid/fixtures.ts'
import type { DemoTable } from '../grid/fixtures.ts'

export const SCENARIOS = ['first-render-50k', 'scroll-1m', 'sort-100k'] as const
type Scenario = (typeof SCENARIOS)[number]

export interface LatticeBench {
  scenarios: ReadonlyArray<Scenario>
  run(name: Scenario): Promise<void>
}

declare global {
  interface Window {
    __latticeBench?: LatticeBench
  }
}

const JUMPS = 50

const componentColumns = () => {
  const lattice: Record<number, LatticeColumnMeta> = {}
  for (let col = 1; col <= 20; col++) lattice[col] = { cell: BadgeCell }
  return lattice
}

/** Wait for the render, then force the layout, so the time includes both. */
async function painted() {
  await renderSettled()
  void document.body.offsetHeight
}

export default class BenchPage extends Component {
  @tracked table: DemoTable | null = null

  private scrollTable = makeTable({
    rowCount: 1_000_000,
    colCount: 200,
    lattice: componentColumns(),
  })
  private sortTable = makeTable({ rowCount: 100_000, colCount: 20 })

  constructor(owner: Owner, args: object) {
    super(owner, args)
    window.__latticeBench = { scenarios: SCENARIOS, run: this.run }
  }

  willDestroy() {
    super.willDestroy()
    delete window.__latticeBench
  }

  run = async (name: Scenario) => {
    switch (name) {
      case 'first-render-50k':
        this.table = makeTable({ rowCount: 50_000, colCount: 20 })
        await painted()
        return
      case 'scroll-1m': {
        this.table = this.scrollTable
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
        this.table = this.sortTable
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
      {{/if}}
    </div>
  </template>
}
