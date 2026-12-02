// @ember-lattice/export in the browser: a real table into the export model, and `download`.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, render } from '@ember/test-helpers'
import { on } from '@ember/modifier'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import './solid.css'
import { download, fromTable, toCsv } from '@ember-lattice/export'
import { makeGroupedTable, makeSalesTable } from 'test-app/charts/fixtures'

module('Charts | export download', function (hooks) {
  setupRenderingTest(hooks)

  test('a button exports the table as CSV, and the browser gets a file', async function (assert) {
    const table = makeSalesTable()
    table.setSorting([{ id: 'sales', desc: true }])
    const saved: Array<{ name: string; href: string; text: Promise<string> }> = []
    // Read the blob URL in the click: `download` releases it in a later task.
    const capture = (event: MouseEvent) => {
      if (!(event.target instanceof HTMLAnchorElement)) return
      const { download: name, href } = event.target
      saved.push({ name, href, text: fetch(href).then(response => response.text()) })
      event.preventDefault()
    }
    document.addEventListener('click', capture, true)
    const save = () => {
      const csv = toCsv(fromTable(table), { eol: '\n' })
      download(new Blob([csv], { type: 'text/csv' }), 'sales.csv')
    }
    try {
      await render(
        <template>
          <button type="button" {{on "click" save}}>Export CSV</button>
        </template>,
      )
      await click('button')
    } finally {
      document.removeEventListener('click', capture, true)
    }
    assert.strictEqual(saved.length, 1)
    assert.strictEqual(saved[0]!.name, 'sales.csv')
    assert.true(saved[0]!.href.startsWith('blob:'))
    assert.dom('a[download]').doesNotExist('the link is removed')
    const text = await saved[0]!.text
    assert.strictEqual(
      text.split('\n').slice(0, 3).join('\n'),
      `Month,Sales,Cost,Trend\nFeb,305,200,"'-2,4,0"\nMar,237,120,`,
    )
    await a11yAuditChecked()
  })

  test('a grouped table: group rows with their level and aggregate, and a totals row', async function (assert) {
    const sheet = fromTable(makeGroupedTable(), { totals: true })
    assert.deepEqual(
      sheet.rows.map(row => [row.group, row.level, row.cells.map(cell => cell.text)]),
      [
        [true, 0, ['East', '', '$30']],
        [false, 1, ['East', 'Jan', '$10']],
        [false, 1, ['East', 'Feb', '$20']],
        [true, 0, ['West', '', '$5']],
        [false, 1, ['West', 'Jan', '$5']],
      ],
    )
    assert.deepEqual(
      sheet.totals?.map(cell => cell.text),
      ['', '', '$35'],
    )
    const csv = toCsv(sheet)
    await render(
      <template>
        <pre class="solid">{{csv}}</pre>
      </template>,
    )
    assert.dom('pre').includesText('Region,Month,Sales')
    await a11yAuditChecked()
  })
})
