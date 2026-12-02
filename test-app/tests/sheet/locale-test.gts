// The Sheet surface: its locale text (ADR 0024). The owner text replaces the aria-labels, the
// tab button, the name of a new sheet and the remote-edit announcement.
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, settled } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { install } from '@harnessed-ts/qunit'
import { SheetHarness } from '@ember-lattice/test-support'
import { setLatticeLocale } from '@ember-lattice/core'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { Workbook } from '@ember-lattice/sheet'
import { LatticeSheet, sheetCellEdit } from '@ember-lattice/sheet/surface'
import type { WorkbookDoc } from '@ember-lattice/sheet'
import { EditController } from '@ember-lattice/editing'
import { CollabSession } from '@ember-lattice/collab'
import { MiniEngine } from 'test-app/sheet/mini-engine'

install(QUnit)

const ids = (p: string, n: number) => Array.from({ length: n }, (_, i) => `${p}${i + 1}`)

const doc = (rows = 30): WorkbookDoc => ({
  styles: { bold: { bold: true } },
  sheets: [
    {
      id: 's1',
      name: 'Budget',
      rows: ids('r', rows),
      cols: ids('c', 5),
      cells: [
        { row: 'r1', col: 'c1', value: 1234.5, format: '#,##0.00' },
        { row: 'r1', col: 'c2', formula: '={{c1,r1}}*2' },
        { row: 'r2', col: 'c1', value: 'Total', style: 'bold' },
        { row: 'r3', col: 'c1', value: 50 },
        { row: 'r1', col: 'c3', value: 7, note: 'Check this' },
        { row: 'r1', col: 'c4', value: 'open' },
        { row: 'r2', col: 'c4', value: 'bogus' },
        { row: 'r1', col: 'c5', value: 'Merged' },
      ],
      merges: [{ start: { row: 'r1', col: 'c5' }, end: { row: 'r2', col: 'c5' } }],
      rules: [
        {
          id: 'big',
          kind: 'value',
          op: '>',
          value: 10,
          style: { color: '#b91c1c' },
          range: { start: { row: 'r3', col: 'c1' }, end: { row: 'r3', col: 'c1' } },
        },
      ],
      validations: [
        {
          id: 'status',
          rule: { kind: 'list', values: ['open', 'closed'] },
          range: { start: { row: 'r1', col: 'c4' }, end: { row: 'r3', col: 'c4' } },
        },
      ],
    },
    { id: 's2', name: 'Data', rows: ids('q', 5), cols: ids('k', 3), cells: [] },
  ],
})

async function setup(rows?: number) {
  const engine = new MiniEngine()
  const book = new Workbook(engine)
  await book.load(doc(rows))
  await engine.idle()
  const editing = new EditController({ onCellEdit: sheetCellEdit })
  return { engine, book, editing }
}

async function idle(engine: MiniEngine) {
  await settled()
  await engine.idle()
  await settled()
}

module('Sheet | locale', function (hooks) {
  setupRenderingTest(hooks)

  test('the owner text replaces the sheet strings and the remote-edit announcement', async function (assert) {
    setLatticeLocale(this.owner, {
      text: {
        'sheet.formula': 'Formel',
        'sheet.tabs': 'Tabellen',
        'sheet.addSheet': 'Tabelle hinzufügen',
        'sheet.newSheetName': 'Tabelle{number}',
        'sheet.remoteChange': '{cell} wurde von einem anderen Benutzer geändert.',
      },
    })
    const { engine, book, editing } = await setup()
    const collab = new CollabSession({
      doc: book,
      transport: { send: () => {} },
      docId: 'd1',
      clientId: 'me',
      seq: 0,
    })
    collab.open()
    await render(
      <template>
        <div style="block-size: 400px">
          <LatticeSheet
            @workbook={{book}}
            @label="Budget"
            @editing={{editing}}
            @collab={{collab}}
          />
        </div>
      </template>,
    )
    const sheet = SheetHarness.named(ember(), 'Budget', {
      formula: 'Formel',
      tabs: 'Tabellen',
      addSheet: 'Tabelle hinzufügen',
    })
    await assert.harness(sheet.formulaBar).isPresent('the formula bar is named Formel')
    assert.deepEqual(await sheet.tabs(), ['Budget', 'Data'], 'the tab list is named Tabellen')
    await sheet.openEditor('A3')
    await sheet.typeInEditor('61')
    collab.receive({
      v: 1,
      type: 'ops',
      docId: 'd1',
      seq: 1,
      clientId: 'ann',
      opId: 'ann-1',
      ops: [{ type: 'setCell', sheet: 's1', row: 'r3', col: 'c1', value: 70 }],
      changes: [],
    })
    await settled()
    assert.strictEqual(await sheet.message(), 'A3 wurde von einem anderen Benutzer geändert.')
    await sheet.cancelEditor()
    await idle(engine)
    await sheet.addSheet()
    await idle(engine)
    assert.strictEqual(await sheet.activeTab(), 'Tabelle3')
    await a11yAuditChecked()
    collab.close()
  })
})
