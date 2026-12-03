// The `LatticeSheet` catalog entry (`@ember-lattice/marquetry/sheet`): cells by A1 ref, with
// formulas in A1 form, on the engine that the app gives.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render, settled } from '@ember/test-helpers'
import { ember } from '@harnessed-ts/ember'
import { SheetHarness } from '@ember-lattice/test-support'
import { Render } from '@ember-marquetry/ember'
import type { Spec } from '@ember-marquetry/core'
import { createLatticeSheetRegistry, latticeSheetCatalog } from '@ember-lattice/marquetry/sheet'
import { MiniEngine } from 'test-app/sheet/mini-engine'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const spec = (): Spec => ({
  root: 'sheet',
  elements: {
    sheet: {
      type: 'LatticeSheet',
      props: {
        label: 'Budget',
        sheets: [
          {
            name: 'Budget',
            rows: 20,
            cols: 4,
            cells: [
              { ref: 'A1', value: 'Cost' },
              { ref: 'A2', value: 12.5, format: '#,##0.00' },
              { ref: 'B2', formula: '=A2*2' },
              { ref: 'B3', formula: '=SUM(B2:B2)' },
            ],
          },
        ],
      },
    },
  },
  state: {},
})

module('Marquetry | LatticeSheet', function (hooks) {
  setupRenderingTest(hooks)

  test('the catalog rejects a cell ref that is not A1', function (assert) {
    const bad = spec()
    const sheet = bad.elements['sheet']!
    bad.elements['sheet'] = {
      ...sheet,
      props: { ...sheet.props, sheets: [{ name: 'S', rows: 2, cols: 2, cells: [{ ref: 'x' }] }] },
    }
    assert.deepEqual(
      latticeSheetCatalog.validate(bad).map(issue => issue.elementId),
      ['sheet'],
    )
  })

  test('a spec renders as a sheet with A1 formulas on the app engine', async function (assert) {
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
    const sheet = SheetHarness.named(ember(), 'Budget')
    assert.strictEqual(await sheet.count(), 1, 'the grid is named Budget')
    assert.strictEqual(await sheet.text('A1'), 'Cost')
    assert.strictEqual(await sheet.text('A2'), '12.50', 'the number format')
    assert.strictEqual(await sheet.text('B2'), '25', 'the A1 formula')
    assert.strictEqual(await sheet.text('B3'), '25', 'the SUM over a range')
    await a11yAuditChecked()
  })
})
