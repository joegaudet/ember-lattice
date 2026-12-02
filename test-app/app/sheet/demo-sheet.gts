// The Sheet demo: a small budget on IronCalc in a worker. With `?gate`, it loads 100k formula
// cells and times one edit to the paint of a dependent cell, with the longest page-thread task.
import Component from '@glimmer/component'
import type Owner from '@ember/owner'
import { tracked } from '@glimmer/tracking'
import { Workbook } from '@ember-lattice/sheet'
import { LatticeSheet, sheetCellEdit } from '@ember-lattice/sheet/surface'
import type { WorkbookDoc } from '@ember-lattice/sheet'
import { EditController } from '@ember-lattice/editing'
import { createWorkerEngine } from '@ember-lattice/formula-ironcalc'
import { Card } from '@ember-joinery/ember'

const ids = (p: string, n: number) => Array.from({ length: n }, (_, i) => `${p}${i + 1}`)

// The sheet takes plain color values and theme tokens (`var(--token)`). The tokens follow the
// theme, so they work in the light and the dark theme.
const budget = (): WorkbookDoc => ({
  styles: { head: { bold: true, fill: 'var(--muted)' } },
  sheets: [
    {
      id: 's1',
      name: 'Budget',
      rows: ids('r', 200),
      cols: ids('c', 8),
      frozen: { rows: 0, cols: 1 },
      cells: [
        { row: 'r1', col: 'c1', value: 'Item', style: 'head' },
        { row: 'r1', col: 'c2', value: 'Cost', style: 'head' },
        { row: 'r1', col: 'c3', value: 'Count', style: 'head' },
        { row: 'r1', col: 'c4', value: 'Total', style: 'head' },
        { row: 'r1', col: 'c5', value: 'Status', style: 'head' },
        ...[1, 2, 3, 4, 5].flatMap(i => {
          const r = `r${i + 1}`
          return [
            { row: r, col: 'c1', value: `Part ${i}` },
            { row: r, col: 'c2', value: i * 12.5, format: '#,##0.00' },
            { row: r, col: 'c3', value: i * 3 },
            { row: r, col: 'c4', formula: `={{c2,${r}}}*{{c3,${r}}}`, format: '#,##0.00' },
            { row: r, col: 'c5', value: i % 2 ? 'open' : 'closed' },
          ]
        }),
        { row: 'r7', col: 'c3', value: 'Sum', note: 'The sum of the totals above.' },
        { row: 'r7', col: 'c4', formula: '=SUM({{c4,r2:c4,r6}})', format: '#,##0.00' },
        { row: 'r9', col: 'c2', value: 'A merged note area' },
      ],
      // One row in the center columns: a span does not cross the frozen column A.
      merges: [{ start: { row: 'r9', col: 'c2' }, end: { row: 'r9', col: 'c4' } }],
      rules: [
        {
          id: 'bars',
          kind: 'dataBar',
          color: 'var(--accent)',
          range: { start: { row: 'r2', col: 'c4' }, end: { row: 'r6', col: 'c4' } },
        },
      ],
      validations: [
        {
          id: 'status',
          rule: { kind: 'list', values: ['open', 'closed'] },
          range: { start: { row: 'r2', col: 'c5' }, end: { row: 'r6', col: 'c5' } },
        },
      ],
    },
    { id: 's2', name: 'Notes', rows: ids('n', 50), cols: ids('m', 5), cells: [] },
  ],
})

/** The gate shape of ADR 0015: B{r} = $A$1*2 + A{r}, 100k formula cells. */
const ROWS = 100_000
const gateDoc = (): WorkbookDoc => ({
  sheets: [
    {
      id: 's1',
      name: 'Gate',
      rows: ids('r', ROWS),
      cols: ['c1', 'c2'],
      cells: ids('r', ROWS).flatMap(r => [
        { row: r, col: 'c1', value: 1 },
        { row: r, col: 'c2', formula: `={{$c1,$r1}}*2+{{c1,${r}}}` },
      ]),
    },
  ],
})

const frame = () => new Promise<number>(resolve => requestAnimationFrame(resolve))

export default class DemoSheet extends Component {
  editing = new EditController({ onCellEdit: sheetCellEdit })
  @tracked book: Workbook | null = null
  @tracked status = 'Loading the engine…'
  @tracked result = ''
  gate = new URLSearchParams(window.location.search).has('gate')

  constructor(owner: Owner, args: object) {
    super(owner, args)
    void this.start()
  }

  async start() {
    const worker = new Worker(new URL('./ironcalc-worker.ts', import.meta.url), { type: 'module' })
    const book = new Workbook(createWorkerEngine(worker))
    const t0 = performance.now()
    await book.load(this.gate ? gateDoc() : budget())
    const load = performance.now() - t0
    this.book = book
    this.status = `Loaded in ${Math.round(load)} ms.`
    if (this.gate) await this.measure(book, load)
  }

  /** Five edits of A1. Each one changes every formula; B5 is in view. */
  async measure(book: Workbook, load: number) {
    for (let i = 0; i < 30; i++) await frame()
    const tasks: number[] = []
    const observer = new PerformanceObserver(list => {
      for (const entry of list.getEntries()) tasks.push(entry.duration)
    })
    observer.observe({ type: 'longtask', buffered: false })
    const paints: number[] = []
    let gap = 0
    for (let edit = 2; edit <= 6; edit++) {
      const target = document.querySelector('[data-row-id="r5"] > [data-column-id="c2"]')
      if (!target) break
      const before = target.textContent
      let last = performance.now()
      let running = true
      void (async () => {
        while (running) {
          const now = await frame()
          gap = Math.max(gap, now - last)
          last = now
        }
      })()
      const start = performance.now()
      const changed = new Promise<void>(resolve => {
        const mo = new MutationObserver(() => {
          if (target.textContent !== before) {
            mo.disconnect()
            resolve()
          }
        })
        mo.observe(target, { subtree: true, childList: true, characterData: true })
      })
      void book.setInput('s1', 'r1', 'c1', String(edit))
      await changed
      await frame()
      paints.push(performance.now() - start)
      running = false
      for (let i = 0; i < 10; i++) await frame()
    }
    observer.disconnect()
    const sorted = [...paints].sort((a, b) => a - b)
    this.result = JSON.stringify({
      formulas: ROWS,
      loadMs: Math.round(load),
      paintMs: paints.map(Math.round),
      medianPaintMs: Math.round(sorted[Math.floor(sorted.length / 2)] ?? 0),
      longestTaskMs: Math.round(Math.max(0, ...tasks)),
      longTasks: tasks.length,
      maxFrameGapMs: Math.round(gap),
    })
  }

  <template>
    <p class="demo-status" role="status">{{this.status}}</p>
    {{#if this.result}}
      <Card @size="sm" as |c|>
        <c.Header><c.Title>Sheet gate</c.Title></c.Header>
        <c.Content><pre data-gate>{{this.result}}</pre></c.Content>
      </Card>
    {{/if}}
    {{#if this.book}}
      <div style="block-size: 70vh">
        <LatticeSheet @workbook={{this.book}} @label="Budget" @editing={{this.editing}} />
      </div>
    {{/if}}
  </template>
}
