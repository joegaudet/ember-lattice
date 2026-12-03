import { module, test } from 'qunit'
import { setupRenderingTest } from 'docs-app/tests/helpers'
import { until } from 'docs-app/tests/helpers/until'
import { render } from '@ember/test-helpers'
import { a11yAuditChecked } from 'docs-app/tests/helpers/a11y-audit-checked'
import { createQuery, testId } from '@harnessed-ts/core'
import { ember } from '@harnessed-ts/ember'
import { BoardHarness } from '@ember-lattice/test-support'
import Kanban from 'docs-app/examples/demos-kanban'

const saved = () => createQuery(ember(), [], testId('saved')).text()

module('Example | demos-kanban', function (hooks) {
  setupRenderingTest(hooks)

  test('a move to another lane saves the new status on the server', async function (assert) {
    await render(<template><Kanban /></template>)
    const board = BoardHarness.named(ember(), 'Tasks by status')
    await until(async () => (await board.cardsIn('todo')).includes('1'), { message: 'the tasks' })
    assert.deepEqual(await board.lanes(), ['todo', 'doing', 'done'])

    await board.keyboardMove('1', [' ', 'ArrowRight', ' '])
    assert.true((await board.cardsIn('doing')).includes('1'))
    await until(async () => (await saved()).startsWith('Saved'), { message: 'the save' })
    assert.strictEqual(await saved(), 'Saved: “Write the ADR (1)” is in Doing.')
    await a11yAuditChecked()
  })
})
