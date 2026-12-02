import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { Card, Spinner } from '@ember-joinery/ember'
import { Workbook } from '@ember-lattice/sheet'
import type { WorkbookDoc } from '@ember-lattice/sheet'
import { LatticeSheet, sheetCellEdit } from '@ember-lattice/sheet/surface'
import { EditController } from '@ember-lattice/editing'
import { createWorkerEngine } from '@ember-lattice/formula-ironcalc'

const ids = (prefix: string, n: number) => Array.from({ length: n }, (_, i) => `${prefix}${i + 1}`)

const ORDERS: [string, number, number][] = [
  ['Ada Lovelace', 40, 3],
  ['Grace Hopper', 86.5, 1],
  ['Alan Turing', 60, 4],
  ['Edsger Dijkstra', 54.25, 1],
  ['Barbara Liskov', 155, 2],
]

/** A reference is `{{column,row}}` by ID, so it stays correct when rows and columns move. */
const doc: WorkbookDoc = {
  styles: { head: { bold: true } },
  sheets: [
    {
      id: 's1',
      name: 'Orders',
      rows: ids('r', 20),
      cols: ids('c', 5),
      cells: [
        { row: 'r1', col: 'c1', value: 'Customer', style: 'head' },
        { row: 'r1', col: 'c2', value: 'Price', style: 'head' },
        { row: 'r1', col: 'c3', value: 'Count', style: 'head' },
        { row: 'r1', col: 'c4', value: 'Total', style: 'head' },
        ...ORDERS.flatMap(([customer, price, count], i) => {
          const r = `r${i + 2}`
          return [
            { row: r, col: 'c1', value: customer },
            { row: r, col: 'c2', value: price, format: '#,##0.00' },
            { row: r, col: 'c3', value: count },
            { row: r, col: 'c4', formula: `={{c2,${r}}}*{{c3,${r}}}`, format: '#,##0.00' },
          ]
        }),
        { row: 'r7', col: 'c3', value: 'Sum', style: 'head' },
        { row: 'r7', col: 'c4', formula: '=SUM({{c4,r2:c4,r6}})', format: '#,##0.00' },
      ],
    },
  ],
}

/** A sheet with IronCalc in a worker. Edit a price or a count: the totals and the sum change. */
export default class SurfacesSheet extends Component {
  @tracked ready = false
  worker = new Worker(new URL('../../workers/ironcalc.worker.ts', import.meta.url), {
    type: 'module',
  })
  book = new Workbook(createWorkerEngine(this.worker))
  editing = new EditController({ onCellEdit: sheetCellEdit })

  constructor(owner: unknown, args: object) {
    super(owner as never, args)
    registerDestructor(this, () => this.worker.terminate())
    void this.book.load(doc).then(() => {
      if (!this.isDestroying) this.ready = true
    })
  }

  <template>
    <Card as |c|>
      <c.Content>
        <div class='demo-frame'>
          {{#if this.ready}}
            <LatticeSheet @workbook={{this.book}} @label='Orders' @editing={{this.editing}} />
          {{else}}
            <Spinner @label='Loading the sheet' />
          {{/if}}
        </div>
      </c.Content>
    </Card>
  </template>
}
