// Charts: the sparkline name takes the locale text and the locale of the owner (ADR 0024).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { setLatticeLocale } from '@ember-lattice/core'
import { Sparkline } from '@ember-lattice/charts'
import { SparklineHarness } from '@ember-lattice/test-support'
import { ember } from '@harnessed-ts/ember'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from '../ui/page-surface.ts'

module('Charts | locale', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the sparkline aria-label is in the owner text and locale', async function (assert) {
    setLatticeLocale(this.owner, {
      locale: 'de-DE',
      text: {
        'charts.sparkline.label': 'Verlauf: Minimum {min}, Maximum {max}, zuletzt {last}',
        'charts.sparkline.noData': 'Verlauf: keine Daten',
      },
    })
    const values = [1.5, 1234, 7]
    const empty: number[] = []
    await render(
      <template>
        <p>Trends</p>
        <Sparkline @value={{values}} />
        <Sparkline @value={{empty}} />
      </template>,
    )
    const sparklines = SparklineHarness.all(ember())
    assert.strictEqual(
      await sparklines.at(0).label(),
      'Verlauf: Minimum 1,5, Maximum 1.234, zuletzt 7',
    )
    assert.strictEqual(await sparklines.at(1).label(), 'Verlauf: keine Daten')
    await a11yAuditChecked()
  })
})
