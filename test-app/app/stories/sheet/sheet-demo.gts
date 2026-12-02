// A small workbook for the sheet stories: a column of numbers, a formula and two sheets. It uses
// the plain TypeScript engine of the tests, so the stories load no IronCalc worker. Each render
// gets a new workbook.
import Component from '@glimmer/component'
import type Owner from '@ember/owner'
import { tracked } from '@glimmer/tracking'
import { waitForPromise } from '@ember/test-waiters'
import { Workbook } from '@ember-lattice/sheet'
import type { WorkbookDoc } from '@ember-lattice/sheet'
import { LatticeSheet, sheetCellEdit } from '@ember-lattice/sheet/surface'
import { EditController } from '@ember-lattice/editing'
import { MiniEngine } from 'test-app/sheet/mini-engine'
import Surface from '../surface.gts'

const ids = (p: string, n: number) => Array.from({ length: n }, (_, i) => `${p}${i + 1}`)

const doc = (): WorkbookDoc => ({
  styles: { bold: { bold: true } },
  sheets: [
    {
      id: 's1',
      name: 'Budget',
      rows: ids('r', 30),
      cols: ids('c', 5),
      cells: [
        { row: 'r1', col: 'c1', value: 1234.5, format: '#,##0.00' },
        { row: 'r1', col: 'c2', formula: '={{c1,r1}}*2' },
        { row: 'r2', col: 'c1', value: 'Total', style: 'bold' },
        { row: 'r3', col: 'c1', value: 50 },
      ],
    },
    { id: 's2', name: 'Data', rows: ids('q', 5), cols: ids('k', 3), cells: [] },
  ],
})

interface Signature {
  Args: { label: string; caption: string }
}

export default class SheetDemo extends Component<Signature> {
  editing = new EditController({ onCellEdit: sheetCellEdit })
  engine = new MiniEngine()
  @tracked book: Workbook | null = null

  constructor(owner: Owner, args: Signature['Args']) {
    super(owner, args)
    // The test waiter keeps the story test from its audit until the sheet shows.
    void waitForPromise(this.load())
  }

  async load() {
    const book = new Workbook(this.engine)
    await book.load(doc())
    await this.engine.idle()
    if (!this.isDestroying) this.book = book
  }

  <template>
    <Surface @caption={{@caption}}>
      {{#if this.book}}
        <div style="block-size: 400px">
          <LatticeSheet @workbook={{this.book}} @label={{@label}} @editing={{this.editing}} />
        </div>
      {{/if}}
    </Surface>
  </template>
}

/** The body cell of a row ID and a column ID in the sheet. */
export const sheetCell = (root: HTMLElement, row: string, col: string) =>
  root.querySelector<HTMLElement>(
    `.lt-body .lt-row[data-row-id="${row}"] > [data-column-id="${col}"]`,
  )

/** The text of a sheet cell. */
export const sheetText = (root: HTMLElement, row: string, col: string) =>
  sheetCell(root, row, col)?.textContent?.trim() ?? ''
