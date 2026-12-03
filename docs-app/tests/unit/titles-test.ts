import { module, test } from 'qunit'
import { title } from 'docs-app/titles'

module('Unit | title', function () {
  test('names read in title case', function (assert) {
    assert.strictEqual(title('row-models'), 'Row Models')
    assert.strictEqual(title('grid.md'), 'Grid')
    assert.strictEqual(title('chart.gts.md'), 'Chart')
  })

  test('acronyms keep their capitals, and small words stay in lower case', function (assert) {
    assert.strictEqual(title('grid-ui'), 'Grid UI')
    assert.strictEqual(title('rtl'), 'RTL')
    assert.strictEqual(title('state-and-views'), 'State and Views')
    assert.strictEqual(title('export-and-charts'), 'Export and Charts')
  })

  test('some names keep their own spelling', function (assert) {
    assert.strictEqual(title('ag-grid'), 'AG Grid')
  })

  test("a section's index page is its overview", function (assert) {
    assert.strictEqual(title('index'), 'Overview')
    assert.strictEqual(title('index.md'), 'Overview')
  })
})
