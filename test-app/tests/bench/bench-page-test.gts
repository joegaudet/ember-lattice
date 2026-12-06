// The bench page of bench/run.mjs (ADR 0008) in its two forms. `/bench` runs the scenarios in the
// engine form (`@table`), and `/bench?form=template` runs them in the template form (`@data` and
// `<g.Column>`, with `<:cell>` blocks in place of cell components). The harness compares the two
// URLs in the same run (NFR-2 of docs/prd/2026-12-04-template-configuration/index.html). The page
// is 1000 px wide and a column is 100 px, so only the first columns are in view.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { find, render } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import BenchPage, { benchForm } from 'test-app/bench/bench-page'

const bench = () => {
  const found = window.__latticeBench
  if (!found) throw new Error('the page set no window.__latticeBench')
  return found
}

const scrollTop = () => (find('.lt-scroller') as HTMLElement).scrollTop

module('Bench | the bench page in the engine form and the template form', function (hooks) {
  setupRenderingTest(hooks)

  test('benchForm reads the form from the query string', function (assert) {
    assert.strictEqual(benchForm(''), 'engine')
    assert.strictEqual(benchForm('?form=template'), 'template')
    assert.strictEqual(benchForm('?runs=2&form=template'), 'template')
    assert.strictEqual(benchForm('?form=other'), 'engine')
  })

  test('with no @form, scroll-1m runs in the engine form, with cell components', async function (assert) {
    await render(<template><BenchPage /></template>)
    assert.strictEqual(bench().form, 'engine')
    await bench().run('scroll-1m')
    assert.dom('.lt-grid').hasAria('colcount', '200')
    assert.dom('.lt-body [data-column-id="c1"] [data-slot="badge"]').exists()
    assert.dom('.lt-cell-block').doesNotExist('a cell component needs no anchor')
    assert.true(scrollTop() > 0, 'the jumps scrolled the grid')
    await a11yAuditChecked()
  })

  test('the template form: first-render-50k renders 50k rows and 20 columns', async function (assert) {
    await render(<template><BenchPage @form="template" /></template>)
    assert.strictEqual(bench().form, 'template')
    await bench().run('first-render-50k')
    assert.dom('.lt-grid').hasAria('colcount', '20')
    assert.dom('.lt-grid').hasAria('rowcount', '50001')
    assert.dom('.lt-header-cell[data-column-id="c1"]').hasText('Column 1')
    await a11yAuditChecked()
  })

  test('the template form: scroll-1m renders 20 cell blocks into anchors', async function (assert) {
    await render(<template><BenchPage @form="template" /></template>)
    assert.strictEqual(bench().form, 'template')
    await bench().run('scroll-1m')
    assert.dom('.lt-grid').hasAria('colcount', '200')
    assert.dom('.lt-grid').hasAria('rowcount', '1000001')
    assert.dom('.lt-body [data-column-id="c1"] .lt-cell-block [data-slot="badge"]').exists()
    assert.dom('.lt-body [data-column-id="c5"] .lt-cell-block [data-slot="badge"]').exists()
    assert.dom('.lt-body [data-column-id="c0"] .lt-cell-block').doesNotExist('a plain column')
    assert.true(scrollTop() > 0, 'the jumps scrolled the grid')
    await a11yAuditChecked()
  })

  test('the template form: sort-100k sorts the column c1', async function (assert) {
    await render(<template><BenchPage @form="template" /></template>)
    assert.strictEqual(bench().form, 'template')
    await bench().run('sort-100k')
    assert.dom('.lt-grid').hasAria('rowcount', '100001')
    assert.dom('.lt-header-cell[data-column-id="c1"]').hasAria('sort', 'ascending')
    await a11yAuditChecked()
  })
})
