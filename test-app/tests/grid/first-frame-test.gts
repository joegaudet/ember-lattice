// The first render of a grid has all the column headers in view. Before the fix, the column
// range was empty in the first frame of a grid that rendered after the app started (only the
// pinned columns), and a role query in that frame saw only the pinned header.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { ember } from '@harnessed-ts/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { GridHarness } from '@ember-lattice/test-support'
import DemoColumns from 'test-app/grid/demo-columns'
import { demoRowId, demoRows } from 'test-app/grid/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

class Gate {
  @tracked open = false
}

module('Grid | first frame', function (hooks) {
  setupRenderingTest(hooks)

  test('a grid that renders later has all its headers in its first frame', async function (assert) {
    const data = demoRows(20)
    const gate = new Gate()
    await render(
      <template>
        <div style="inline-size: 800px; block-size: 300px">
          {{#if gate.open}}
            <LatticeGrid
              @data={{data}}
              @getRowId={{demoRowId}}
              @label="Orders"
              @rowHeight={{32}}
              as |g|
            >
              <DemoColumns @g={{g}} @count={{4}} />
            </LatticeGrid>
          {{/if}}
        </div>
      </template>,
    )
    // The DOM of the first render that has the grid: read in the mutation callback, before any
    // later render. The grid opens outside of `render`, as a grid does after a data load.
    let first: { headers: number; rows: number } | null = null
    const observer = new MutationObserver(() => {
      const element = document.querySelector('[role="grid"]')
      if (first || !element) return
      first = {
        headers: element.querySelectorAll('[role="columnheader"]').length,
        rows: element.querySelectorAll('.lt-body [role="row"]').length,
      }
    })
    observer.observe(document.body, { childList: true, subtree: true })
    gate.open = true
    await new Promise(resolve => setTimeout(resolve, 100))
    observer.disconnect()
    const seen = first as { headers: number; rows: number } | null
    assert.strictEqual(seen?.headers, 4, 'all the headers in the first render')
    const grid = GridHarness.named(ember(), 'Orders')
    assert.deepEqual(await grid.headers().self.texts(), [
      'Column 0',
      'Column 1',
      'Column 2',
      'Column 3',
    ])
    await a11yAuditChecked()
  })
})
