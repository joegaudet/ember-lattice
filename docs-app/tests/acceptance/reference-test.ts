import { module, test } from 'qunit'
import { setupApplicationTest } from 'docs-app/tests/helpers'
import { click, find, findAll, visit, waitFor } from '@ember/test-helpers'
import { a11yAudit } from 'ember-a11y-testing/test-support'
import API_PACKAGES from 'docs-app/api-packages.json'

const moduleOf = (id: string) => `[data-test-api-module="${id}"]`
const exportOf = (name: string) => `[data-test-api-export="${name}"]`

/** Opens a module of the page's reference, and waits for its docs to render. */
async function open(id: string, expected: string) {
  await click(`${moduleOf(id)} > summary`)
  await waitFor(`${moduleOf(id)} ${expected}`, { timeout: 20000 })
}

/**
 * The Reference pages come from each package's type declarations (Kolay's TypeDoc JSON, refined
 * by api-docs.mjs): every public module, and opened, each export's docs.
 */
module('Acceptance | API reference', function (hooks) {
  setupApplicationTest(hooks)

  test('each package has its page, and the page lists its modules', async function (assert) {
    for (const name of API_PACKAGES) {
      const page = name.replace('@ember-lattice/', '')
      await visit(`/reference/${page}.md`)
      await waitFor(`[data-test-api-reference="${name}"] [data-test-api-module]`, {
        timeout: 20000,
      })
      assert.dom('[data-test-api-count]').includesText('modules', name)
    }
  })

  // The protocol, not the engine: the engine has hundreds of exports, and to render all their
  // docs at once takes longer than the browser timeout of the test runner on a busy machine.
  test("a plain TypeScript package: a function's docs", async function (assert) {
    await visit('/reference/protocol.md')
    await waitFor('[data-test-api-module]', { timeout: 20000 })
    assert.dom(moduleOf('index')).doesNotHaveAttribute('open', 'modules start closed')
    assert.dom(`${moduleOf('index')} summary`).includesText('@ember-lattice/protocol')
    await open('index', `${exportOf('parseRowsRequest')} .typedoc__declaration`)
    assert.dom(`${exportOf('parseRowsRequest')} [data-test-api-kind]`).hasText('function')
    assert.dom(`${moduleOf('index')} pre.api-import`).includesText("from '@ember-lattice/protocol'")
    await a11yAudit()
  })

  test("an open module's import line is highlighted as TypeScript", async function (assert) {
    await visit('/reference/protocol.md')
    await waitFor('[data-test-api-module]', { timeout: 20000 })
    const line = `${moduleOf('index')} pre.api-import`
    assert.dom(line).doesNotExist('a closed module has no import line')

    await open('index', `${exportOf('parseRowsRequest')} .typedoc__declaration`)
    assert.dom(line).hasClass('shiki', 'Shiki highlights the line')
    assert.dom(line).includesText("from '@ember-lattice/protocol'", 'the text of the line')
    const tokens = findAll(`${line} .line > span`).map(token => token.textContent)
    assert.true(tokens.includes('import'), 'the keyword is a token')
    assert.true(tokens.includes('from'), 'the second keyword is a token')
    await a11yAudit()
  })

  test("the surfaces: a component's arguments", async function (assert) {
    await visit('/reference/ember.md')
    await waitFor('[data-test-api-module]', { timeout: 20000 })
    await open('index', `${exportOf('LatticeGrid')} .typedoc__component-signature__arg`)
    const grid = find(exportOf('LatticeGrid'))!
    assert.dom('[data-test-api-kind]', grid).hasText('component')
    const args = [
      ...grid.querySelectorAll('.typedoc__component-signature__arg .typedoc__name'),
    ].map(arg => arg.textContent?.trim())
    for (const arg of ['@table', '@label', '@rowHeight', '@rowModel']) {
      assert.true(args.includes(arg), arg)
    }
    await a11yAudit()
  })

  test('the harnesses of the test support', async function (assert) {
    await visit('/reference/test-support.md')
    await waitFor('[data-test-api-module]', { timeout: 20000 })
    const ids = findAll('[data-test-api-module]').map(module =>
      module.getAttribute('data-test-api-module'),
    )
    assert.deepEqual(ids, ['index'], 'one entry point')
    await open('index', `${exportOf('GridHarness')} .typedoc__declaration`)
    assert.dom(exportOf('GridHarness')).includesText('rowCount')
    await a11yAudit()
  })
})
