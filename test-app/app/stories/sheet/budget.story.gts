// The Sheet surface (`@ember-lattice/sheet/surface`): a small budget with formulas, formats, a
// note, a merge and a list validation. It uses the plain TypeScript engine of the tests, so the
// story loads no IronCalc worker.
import Component from '@glimmer/component'
import type Owner from '@ember/owner'
import { tracked } from '@glimmer/tracking'
import { waitForPromise } from '@ember/test-waiters'
import { Workbook } from '@ember-lattice/sheet'
import type { WorkbookDoc } from '@ember-lattice/sheet'
import { LatticeSheet, sheetCellEdit } from '@ember-lattice/sheet/surface'
import { EditController } from '@ember-lattice/editing'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { until } from '../play.ts'
import { MiniEngine } from 'test-app/sheet/mini-engine'

const ids = (p: string, n: number) => Array.from({ length: n }, (_, i) => `${p}${i + 1}`)

const budget = (): WorkbookDoc => ({
  styles: { head: { bold: true } },
  sheets: [
    {
      id: 's1',
      name: 'Budget',
      rows: ids('r', 40),
      cols: ids('c', 5),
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
        { row: 'r9', col: 'c1', value: 'A merged area' },
      ],
      merges: [{ start: { row: 'r9', col: 'c1' }, end: { row: 'r10', col: 'c3' } }],
      validations: [
        {
          id: 'status',
          rule: { kind: 'list', values: ['open', 'closed'] },
          range: { start: { row: 'r2', col: 'c5' }, end: { row: 'r6', col: 'c5' } },
        },
      ],
    },
    { id: 's2', name: 'Notes', rows: ids('n', 20), cols: ids('m', 4), cells: [] },
  ],
})

class BudgetSheet extends Component<{ Args: { label: string } }> {
  editing = new EditController({ onCellEdit: sheetCellEdit })
  @tracked book: Workbook | null = null

  constructor(owner: Owner, args: { label: string }) {
    super(owner, args)
    // The test waiter keeps the story test from its audit until the sheet shows.
    void waitForPromise(this.load())
  }

  async load() {
    const engine = new MiniEngine()
    const book = new Workbook(engine)
    await book.load(budget())
    await engine.idle()
    if (!this.isDestroying) this.book = book
  }

  <template>
    {{#if this.book}}
      <div style="block-size: 400px">
        <LatticeSheet @workbook={{this.book}} @label={{@label}} @editing={{this.editing}} />
      </div>
    {{/if}}
  </template>
}

export const story = {
  name: 'Lattice/Sheet/Budget',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'Budget' },
  }),
  play: async ({ element, step }: PlayContext) => {
    const text = (row: string) =>
      element
        .querySelector(`.lt-body .lt-row[data-row-id="${row}"] > [data-column-id="c4"]`)
        ?.textContent?.trim()
    await step('the formulas show their values', async () => {
      // D2 is =B2*C2 (12.5 * 3), D7 is =SUM(D2:D6).
      await until(() => text('r2') === '37.50' && text('r7') === '2,062.50', 'D2 and D7')
    })
  },
}

export const template = <template><BudgetSheet @label={{story.props.label}} /></template>
