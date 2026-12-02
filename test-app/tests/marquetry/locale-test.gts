// Marquetry: a catalog component takes the locale text of the app owner (ADR 0024). The sheet
// entry makes its own edit controller, so the controller must get the owner too.
import { module, test } from 'qunit'
import * as QUnit from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, settled } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { install } from '@harnessed-ts/qunit'
import { GridEditHarness, SheetHarness } from '@ember-lattice/test-support'
import { Render } from '@ember-marquetry/ember'
import type { Spec } from '@ember-marquetry/core'
import { setLatticeLocale } from '@ember-lattice/core'
import { createLatticeSheetRegistry, latticeSheetCatalog } from '@ember-lattice/marquetry/sheet'
import { MiniEngine } from 'test-app/sheet/mini-engine'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

install(QUnit)

const spec = (): Spec => ({
  root: 'sheet',
  elements: {
    sheet: {
      type: 'LatticeSheet',
      props: {
        label: 'Budget',
        sheets: [{ name: 'Budget', rows: 5, cols: 2, cells: [{ ref: 'A1', value: 1 }] }],
      },
    },
  },
  state: {},
})

module('Marquetry | locale', function (hooks) {
  setupRenderingTest(hooks)

  test('the sheet entry shows the owner text, and announces a save in it', async function (assert) {
    setLatticeLocale(this.owner, {
      text: { 'sheet.formula': 'Formel', 'editing.savedCell': '{column} gespeichert' },
    })
    const engines: MiniEngine[] = []
    const registry = createLatticeSheetRegistry({
      engine: () => {
        const engine = new MiniEngine()
        engines.push(engine)
        return engine
      },
    })
    const doc = spec()
    await render(
      <template>
        <Render @spec={{doc}} @catalog={{latticeSheetCatalog}} @registry={{registry}} />
      </template>,
    )
    await engines[0]!.idle()
    await settled()
    const sheet = SheetHarness.named(ember(), 'Budget', { formula: 'Formel' })
    await assert.harness(sheet.formulaBar).isPresent('the formula bar is named Formel')
    await sheet.edit('A1', '2')
    await engines[0]!.idle()
    await settled()
    assert.strictEqual(
      await GridEditHarness.named(ember(), 'Budget').editMessage(),
      'A gespeichert',
    )
    await a11yAuditChecked()
  })
})
