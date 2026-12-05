// The server row model on LatticeGrid: lazy group levels, a block cache for each group, the
// grand total row and transactions by route (plan 5.2).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, findAll, render, scrollTo, settled, waitUntil } from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { ServerRowModel } from '@ember-lattice/data'
import { rowExpandingFeature, tableFeatures } from '@ember-lattice/core'
import { applyGridState, gridState } from '@ember-lattice/state'
import PersonColumns from 'test-app/data/person-columns'
import { KeptModel, peopleSource, serverFeatures } from 'test-app/data/fixtures'
import type { Person } from 'test-app/data/fixtures'
import { renderedTable, serverTable } from 'test-app/grid/table-of'

const ROW_H = 32
const row = (ariaRow: number) => find(`.lt-body .lt-row[aria-rowindex="${ariaRow}"]`)
const textIn = (ariaRow: number, column: string) =>
  row(ariaRow)
    ?.querySelector(`[data-column-id="${CSS.escape(column)}"]`)
    ?.textContent?.trim()

/** The server features and the expanding feature: the expanded groups are table state. */
const expandingFeatures = tableFeatures({ ...serverFeatures, rowExpandingFeature })
const byTeam = { grouping: ['team'] }

module('Data | server row model', function (hooks) {
  setupRenderingTest(hooks)

  test('group rows expand lazily, each with its own block cache', async function (assert) {
    const source = peopleSource(30)
    source.auto = true
    const kept = new KeptModel(
      ServerRowModel.forGrid({
        source,
        blockSize: 20,
        aggregate: [{ column: 'salary', fn: 'sum' }],
      }),
    )
    await render(
      <template>
        <LatticeGrid
          @rowModel={{kept.rowModel}}
          @features={{serverFeatures}}
          @initialState={{byTeam}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    const model = kept.model
    await waitUntil(() => row(2)?.getAttribute('aria-expanded'))
    assert
      .dom('.lt-grid')
      .hasAttribute('role', 'treegrid')
      .hasAria('rowcount', '5', 'three groups, the header row and the total row')
    assert.dom(row(2)).hasAria('level', '1').hasAria('expanded', 'false')
    assert.dom(row(2)!.querySelector('.lt-group-label')).hasText('blue (10)')
    assert.deepEqual(source.requests[0]?.group, { by: ['team'], keys: [] })
    const blueSum = Array.from({ length: 10 }, (_, k) => 1000 + 3 * k + 2).reduce((a, b) => a + b)
    assert.strictEqual(textIn(2, 'salary'), String(blueSum), 'the aggregate shows in its column')
    assert.strictEqual(model.grandTotal?.['salary'], 30 * 1000 + (29 * 30) / 2, 'the grand total')

    await click(row(2)!.querySelector('.lt-group-toggle')!)
    await waitUntil(() => textIn(3, 'name') === 'Person 2')
    assert.deepEqual(source.requests.at(-1)?.group, { by: ['team'], keys: ['blue'] })
    assert.dom(row(2)).hasAria('expanded', 'true')
    assert.dom(row(3)).hasAria('level', '2').doesNotHaveAria('expanded')
    assert.dom('.lt-grid').hasAria('rowcount', '15')
    assert.dom(row(13)!.querySelector('.lt-group-label')).hasText('green (10)')
    await a11yAuditChecked()

    model.applyTransaction({
      v: 1,
      route: ['blue'],
      update: [{ id: 2, name: 'Ada', team: 'blue', salary: 1 }],
    })
    await settled()
    assert.strictEqual(textIn(3, 'name'), 'Ada', 'a transaction by route updates the row in place')

    await click(row(2)!.querySelector('.lt-group-toggle')!)
    assert.dom('.lt-grid').hasAria('rowcount', '5')
    assert.dom(row(3)).hasAria('level', '1')
    await a11yAuditChecked()
  })

  test('without grouping, it is a flat grid of leaf rows', async function (assert) {
    const source = peopleSource(30)
    source.auto = true
    const rows = ServerRowModel.forGrid({ source, blockSize: 20 })
    await render(
      <template>
        <LatticeGrid
          @rowModel={{rows}}
          @features={{serverFeatures}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await waitUntil(() => textIn(2, 'name') === 'Person 0')
    assert.dom('.lt-grid').hasAttribute('role', 'grid').hasAria('rowcount', '31')
    assert.strictEqual(findAll('.lt-group-toggle').length, 0)
    await a11yAuditChecked()
  })

  test('the expanded groups are the table expanded state, so a saved view keeps them', async function (assert) {
    const source = peopleSource(30)
    source.auto = true
    const host = LatticeGrid.stateHost()
    const rows = ServerRowModel.forGrid({ source, blockSize: 20 })
    await render(
      <template>
        <LatticeGrid
          @rowModel={{rows}}
          @features={{expandingFeatures}}
          @initialState={{byTeam}}
          @stateHost={{host}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await waitUntil(() => row(2)?.getAttribute('aria-expanded'))
    await click(row(2)!.querySelector('.lt-group-toggle')!)
    await waitUntil(() => textIn(3, 'name') === 'Person 2')
    const saved = gridState(renderedTable(host))
    assert.deepEqual(
      saved.expanded,
      { 'group:["blue"]': true },
      'the table holds the expanded group',
    )

    // The saved view goes on the new table after its first render, before the first paint.
    const restored = LatticeGrid.stateHost()
    restored.onTable(table => applyGridState(table, saved))
    const source2 = peopleSource(30)
    source2.auto = true
    const rows2 = ServerRowModel.forGrid({ source: source2, blockSize: 20 })
    await render(
      <template>
        <LatticeGrid
          @rowModel={{rows2}}
          @features={{expandingFeatures}}
          @initialState={{byTeam}}
          @stateHost={{restored}}
          @label="People"
          @rowHeight={{ROW_H}}
          as |g|
        >
          <PersonColumns @g={{g}} />
        </LatticeGrid>
      </template>,
    )
    await waitUntil(() => textIn(3, 'name') === 'Person 2')
    assert.dom(row(2)).hasAria('expanded', 'true')
    assert.dom('.lt-grid').hasAria('rowcount', '14')

    await click(row(2)!.querySelector('.lt-group-toggle')!)
    assert.deepEqual(
      gridState(renderedTable(restored)).expanded,
      {},
      'a collapse writes the table state',
    )
    assert.dom('.lt-grid').hasAria('rowcount', '4')
    await a11yAuditChecked()
  })

  test('the grand total is a row pinned to the bottom, and pivot columns go under their keys', async function (assert) {
    const source = peopleSource(30)
    source.auto = true
    const sum = { column: 'salary', fn: 'sum' } as const
    const rows = ServerRowModel.forGrid({
      source,
      blockSize: 20,
      aggregate: [sum],
      pivot: { by: ['team'], values: [sum] },
    })
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid
            @rowModel={{rows}}
            @features={{serverFeatures}}
            @initialState={{byTeam}}
            @label="People"
            @rowHeight={{ROW_H}}
            as |g|
          >
            <PersonColumns @g={{g}} />
          </LatticeGrid>
        </div>
      </template>,
    )
    await waitUntil(() => find('.lt-total-row') && findAll('.lt-header-row').length === 2)
    const pivot = (team: string) => JSON.stringify([team, 'sum(salary)'])

    assert.dom('.lt-grid').hasAria('colcount', '6', 'three columns and three pivot columns')
    assert.deepEqual(
      findAll('.lt-group-header .lt-header-label').map(e => e.textContent?.trim()),
      ['blue', 'green', 'red'],
      'a header group for each pivot key',
    )
    assert
      .dom(`.lt-header-cell[data-column-id="${CSS.escape(pivot('blue'))}"]`)
      .hasText('sum(salary)')
    await waitUntil(() => textIn(3, pivot('blue')) !== undefined)
    assert.strictEqual(textIn(3, pivot('blue')), '10155', 'the pivot cell of the blue group')
    assert.strictEqual(textIn(3, pivot('green')), '', 'no green rows in the blue group')

    assert.dom('.lt-grid').hasAria('rowcount', '6', 'three groups, two header rows, the total row')
    assert.dom('.lt-footer').hasAttribute('role', 'rowgroup')
    assert.dom('.lt-footer .lt-total-row').hasAria('rowindex', '6')
    assert
      .dom('.lt-total-row [aria-colindex="1"]')
      .hasText('Total', 'the label is in the first column')
    assert.dom('.lt-total-row [data-column-id="salary"]').hasText('30435')
    const footer = find('.lt-footer')!.getBoundingClientRect()
    const scroller = find('.lt-scroller')!.getBoundingClientRect()
    assert.true(footer.bottom <= scroller.bottom + 0.5, 'the total row is in view')
    await a11yAuditChecked()
  })

  test('a pivot change keeps a column that the app added after the model', async function (assert) {
    const source = peopleSource(30)
    source.auto = true
    const sum = { column: 'salary', fn: 'sum' } as const
    const rows = ServerRowModel.forGrid({
      source,
      blockSize: 20,
      aggregate: [sum],
      pivot: { by: ['team'], values: [sum] },
    })
    class App {
      @tracked double = false
    }
    const app = new App()
    const doubled = (p: Person) => p.salary * 2
    const host = LatticeGrid.stateHost()
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid
            @rowModel={{rows}}
            @features={{serverFeatures}}
            @initialState={{byTeam}}
            @stateHost={{host}}
            @label="People"
            @rowHeight={{ROW_H}}
            as |g|
          >
            <PersonColumns @g={{g}} />
            {{#if app.double}}
              <g.Column @id="double" @label="Double" @value={{doubled}} />
            {{/if}}
          </LatticeGrid>
        </div>
      </template>,
    )
    await waitUntil(() => findAll('.lt-header-row').length === 2)
    assert.dom('.lt-grid').hasAria('colcount', '6')

    // The app adds a column after the row model: the model must not keep a copy of the columns.
    app.double = true
    await settled()
    assert.dom('.lt-grid').hasAria('colcount', '7', 'the new column and the three pivot columns')

    // A filter changes the pivot columns: one team is left.
    serverTable(host).setColumnFilters([{ id: 'team', value: ['blue'] }])
    await waitUntil(() => find('.lt-grid')?.getAttribute('aria-colcount') !== '7')
    assert.dom('.lt-grid').hasAria('colcount', '5', 'four columns and one pivot column')
    assert.dom('.lt-header-cell[data-column-id="double"]').exists('the column of the app stays')
    await a11yAuditChecked()
  })

  test('the total row stays at the bottom of the view while the rows scroll', async function (assert) {
    const source = peopleSource(300)
    source.auto = true
    const rows = ServerRowModel.forGrid({
      source,
      blockSize: 100,
      aggregate: [{ column: 'salary', fn: 'sum' }],
    })
    await render(
      <template>
        <div style="block-size: 300px">
          <LatticeGrid
            @rowModel={{rows}}
            @features={{serverFeatures}}
            @label="People"
            @rowHeight={{ROW_H}}
            as |g|
          >
            <PersonColumns @g={{g}} />
          </LatticeGrid>
        </div>
      </template>,
    )
    await waitUntil(() => find('.lt-total-row') && textIn(2, 'name') === 'Person 0')
    const scroller = find('.lt-scroller') as HTMLElement
    // The footer end in the scroller's own px (the test container is scaled).
    const footerEnd = () => {
      const view = scroller.getBoundingClientRect()
      const scale = view.height / scroller.offsetHeight
      return (find('.lt-footer')!.getBoundingClientRect().bottom - view.top) / scale
    }
    assert.true(
      Math.abs(footerEnd() - scroller.clientHeight) <= 1,
      'at the top, the total row is at the view end',
    )
    await scrollTo(scroller, 0, 3000)
    assert.true(
      Math.abs(footerEnd() - scroller.clientHeight) <= 1,
      'after a scroll, it is still there',
    )
    assert.dom('.lt-grid').hasAria('rowcount', '302', '300 rows, the header row, the total row')
    await a11yAuditChecked()
  })
})
