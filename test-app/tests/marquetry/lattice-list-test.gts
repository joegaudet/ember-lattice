// The `LatticeList` catalog entry: a listbox of items from the spec, with a bound selection.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, render } from '@ember/test-helpers'
import { Render } from '@ember-marquetry/ember'
import type { Spec } from '@ember-marquetry/core'

type State = Record<string, unknown>
import { latticeCatalog, latticeRegistry } from '@ember-lattice/marquetry'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const spec = (): Spec => ({
  root: 'list',
  elements: {
    list: {
      type: 'LatticeList',
      props: {
        label: 'Messages',
        items: Array.from({ length: 50 }, (_, i) => ({
          id: `m${i}`,
          title: `Message ${i}`,
          description: i % 2 ? 'Read' : 'New',
        })),
        selection: { $bind: '/selected' },
        height: 300,
      },
    },
  },
  state: { selected: [] },
})

module('Marquetry | LatticeList', function (hooks) {
  setupRenderingTest(hooks)

  test('the catalog rejects an item with no title', function (assert) {
    const bad = spec()
    const list = bad.elements['list']!
    bad.elements['list'] = { ...list, props: { ...list.props, items: [{ id: 'a' }] } }
    assert.deepEqual(
      latticeCatalog.validate(bad).map(issue => issue.elementId),
      ['list'],
    )
  })

  test('a spec renders as a virtual listbox, and a click writes the bound selection', async function (assert) {
    const doc = spec()
    const states: State[] = []
    const record = (state: State) => states.push(state)
    await render(
      <template>
        <Render
          @spec={{doc}}
          @catalog={{latticeCatalog}}
          @registry={{latticeRegistry}}
          @onStateChange={{record}}
        />
      </template>,
    )
    assert.dom('[role="listbox"]').hasAria('label', 'Messages')
    assert.dom('.lt-list-item[data-item-id="m0"]').hasText('Message 0 New')
    assert.dom('.lt-list-item[data-item-id="m49"]').doesNotExist('the list is virtual')

    await click('.lt-list-item[data-item-id="m1"]')
    assert.dom('.lt-list-item[data-item-id="m1"]').hasAria('selected', 'true')
    assert.deepEqual(states.at(-1), { selected: ['m1'] })
    await a11yAuditChecked()
  })
})
