// The server row model in a template-form grid (ADR 0028, FR-6): the grid owns the table, so the
// app gives a function that makes the model from it. The pivot columns of the server go after
// the declared columns, and a declaration that an if adds later keeps them.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, findAll, render, settled, waitUntil } from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { LatticeGrid } from '@ember-lattice/ember'
import { ServerRowModel } from '@ember-lattice/data'
import { peopleSource, serverFeatures, type Person } from 'test-app/data/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const leafIds = () =>
  findAll('.lt-header-row:last-child .lt-header-cell').map(e => e.getAttribute('data-column-id'))

class Shown {
  @tracked double = false
}

// With `@rowModel` and no `@data`, the grid does not know the row type, so `@value` takes an
// `unknown` row (a type gap of the template form).
const double = (row: unknown) => (row as Person).salary * 2

module('Data | server row model in the template form', function (hooks) {
  setupRenderingTest(hooks)

  test('the grid shows the declared columns and the pivot columns', async function (assert) {
    const source = peopleSource(30)
    source.auto = true
    const sum = { column: 'salary', fn: 'sum' } as const
    const model = ServerRowModel.forGrid({
      source,
      blockSize: 20,
      aggregate: [sum],
      pivot: { by: ['team'], values: [sum] },
    })
    const initialState = { grouping: ['team'] }
    const shown = new Shown()
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid
            @rowModel={{model}}
            @features={{serverFeatures}}
            @initialState={{initialState}}
            @stateHost={{host}}
            @label="People"
            @rowHeight={{32}}
            as |g|
          >
            <g.Column @id="name" @label="Name" />
            <g.Column @id="team" @label="Team" />
            {{#if shown.double}}
              <g.Column @id="double" @label="Double" @value={{double}} />
            {{/if}}
            <g.Column @id="salary" @label="Salary" />
          </LatticeGrid>
        </div>
      </template>,
    )
    await waitUntil(() => findAll('.lt-header-row').length === 2)
    const options = Reflect.get(host.table ?? {}, 'options') as Record<string, unknown>
    assert.deepEqual(
      [options['manualSorting'], options['manualFiltering'], options['manualGrouping']],
      [true, true, true],
      'with a @rowModel, the server sorts, filters and groups',
    )
    const pivot = (team: string) => JSON.stringify([team, 'sum(salary)'])
    assert.dom('.lt-grid').hasAria('colcount', '6', 'three declared columns, three pivot columns')
    assert.deepEqual(
      findAll('.lt-group-header .lt-header-label').map(e => e.textContent?.trim()),
      ['blue', 'green', 'red'],
      'a header group for each pivot key',
    )
    await waitUntil(() => find(`.lt-body [data-column-id="${CSS.escape(pivot('blue'))}"]`))

    shown.double = true
    await settled()
    assert.dom('.lt-grid').hasAria('colcount', '7', 'the new declaration and the pivot columns')
    assert.deepEqual(
      leafIds().slice(0, 4),
      ['team', 'name', 'double', 'salary'],
      'the grouped column first (the engine default), then the template order, then the pivot',
    )
    await a11yAuditChecked()
  })
})
