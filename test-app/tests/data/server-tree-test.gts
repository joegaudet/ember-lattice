// Server-side tree data (ADR 0022): the server row model loads the children of a tree row when
// the row expands. Each level has its own block cache.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, find, render, waitUntil } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import { arrayDataSource, ServerRowModel } from '@ember-lattice/data'
import { constructTable } from '@ember-lattice/core'
import type { AllowList, RowsRequest, RowsResponse } from '@ember-lattice/protocol'
import { serverFeatures } from 'test-app/data/fixtures'

interface Folder {
  id: number
  parent_id: number | null
  name: string
  size: number
}

const ROW_H = 32
const row = (ariaRow: number) => find(`.lt-body .lt-row[aria-rowindex="${ariaRow}"]`)
const labelIn = (ariaRow: number) =>
  row(ariaRow)?.querySelector('.lt-group-label')?.textContent?.trim()
const textIn = (ariaRow: number, column: string) =>
  row(ariaRow)?.querySelector(`[data-column-id="${column}"]`)?.textContent?.trim()

const allow: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true },
  { name: 'parent_id', type: 'number', parent: true },
  { name: 'name', type: 'string', sort: true },
  { name: 'size', type: 'number', sort: true },
]
const folders: Folder[] = [
  { id: 1, parent_id: null, name: 'docs', size: 10 },
  { id: 2, parent_id: null, name: 'src', size: 20 },
  { id: 3, parent_id: null, name: 'empty', size: 5 },
  { id: 4, parent_id: 2, name: 'api', size: 7 },
  { id: 5, parent_id: 2, name: 'ui', size: 3 },
  { id: 6, parent_id: 1, name: 'readme', size: 1 },
  { id: 8, parent_id: 4, name: 'v1', size: 2 },
  { id: 9, parent_id: 4, name: 'v2', size: 6 },
]

module('Data | server row model | tree data', function (hooks) {
  setupRenderingTest(hooks)

  test('tree rows load their children lazily on expand', async function (assert) {
    const inner = arrayDataSource(folders, allow)
    const requests: RowsRequest[] = []
    const source = {
      ...inner,
      getRows(request: RowsRequest, signal: AbortSignal): Promise<RowsResponse<Folder>> {
        requests.push(request)
        return inner.getRows(request, signal)
      },
    }
    const table = constructTable({
      features: serverFeatures,
      columns: [
        { id: 'name', accessorKey: 'name', header: 'Name', size: 160 },
        { id: 'size', accessorKey: 'size', header: 'Size', size: 100 },
      ],
      data: [] as Folder[],
      manualSorting: true,
      manualFiltering: true,
      manualGrouping: true,
    })
    const model = new ServerRowModel({
      source,
      table,
      blockSize: 20,
      tree: { key: 'id', label: 'name' },
    })
    await render(
      <template>
        <LatticeGrid @table={{table}} @rowModel={{model}} @label="Folders" @rowHeight={{ROW_H}} />
      </template>,
    )
    await waitUntil(() => row(2)?.getAttribute('aria-expanded'))
    assert
      .dom('.lt-grid')
      .hasAttribute('role', 'treegrid')
      .hasAria('rowcount', '4', 'three roots and the header row')
    assert.deepEqual(requests.length, 1, 'one request for the roots')
    assert.deepEqual(requests[0]?.tree, { keys: [] })
    assert.dom(row(2)).hasAria('level', '1').hasAria('expanded', 'false')
    assert.strictEqual(labelIn(2), 'docs (1)', 'a tree row with children shows its child count')
    assert.strictEqual(labelIn(3), 'src (2)')
    assert.dom(row(4)).hasAria('level', '1').doesNotHaveAria('expanded', 'a row with no children')
    assert.strictEqual(textIn(4, 'name'), 'empty')

    await click(row(3)!.querySelector('.lt-group-toggle')!)
    await waitUntil(() => labelIn(4) === 'api (2)')
    assert.deepEqual(requests.at(-1)?.tree, { keys: [2] }, 'the children load on expand')
    assert.dom(row(3)).hasAria('expanded', 'true')
    assert.dom(row(4)).hasAria('level', '2').hasAria('expanded', 'false')
    assert.dom(row(5)).hasAria('level', '2').doesNotHaveAria('expanded')
    assert.strictEqual(textIn(5, 'name'), 'ui')
    assert.dom('.lt-grid').hasAria('rowcount', '6')

    await click(row(4)!.querySelector('.lt-group-toggle')!)
    await waitUntil(() => textIn(5, 'name') === 'v1')
    assert.deepEqual(requests.at(-1)?.tree, { keys: [2, 4] }, 'the path of keys to the parent')
    assert.dom(row(5)).hasAria('level', '3')
    assert.strictEqual(textIn(6, 'name'), 'v2')
    assert.strictEqual(textIn(7, 'name'), 'ui')
    await a11yAuditChecked()

    await click(row(3)!.querySelector('.lt-group-toggle')!)
    await waitUntil(() => textIn(4, 'name') === 'empty')
    assert.dom('.lt-grid').hasAria('rowcount', '4', 'a collapse hides the levels below')
    await a11yAuditChecked()
  })
})
