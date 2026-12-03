import { module, test } from 'qunit'
import { exampleNames, exampleTestNames, loadExample } from 'docs-app/examples/index'

/** Every file in the examples' folders: `dashboard-01/nav-main.gts`, `lazy/exchange-rates.ts`. */
const folderFiles = Object.keys(
  import.meta.glob(['../../app/examples/*/*.gts', '../../app/examples/*/*.ts']),
)
  .map(path => path.slice('../../app/examples/'.length))
  .sort()

/**
 * Every example in docs-app/app/examples has its test in docs-app/tests/examples, and every
 * test there has its example. Without this, an example with no test would only lose its Test
 * tab, and nothing would fail.
 */
module('Unit | examples', function () {
  test('every example has a test', function (assert) {
    const tested = new Set(exampleTestNames())
    const untested = exampleNames().filter(name => !tested.has(name))
    assert.deepEqual(untested, [], 'add docs-app/tests/examples/<name>-test.gts for each of these')
  })

  test('every example test has its example', function (assert) {
    const examples = new Set(exampleNames())
    const orphans = exampleTestNames().filter(name => !examples.has(name))
    assert.deepEqual(orphans, [], 'these tests have no docs-app/app/examples/<name>.gts')
  })

  test('every example test ends in an axe audit', async function (assert) {
    const unaudited: string[] = []
    for (const name of exampleTestNames()) {
      const example = await loadExample(name)
      if (!example?.test) continue
      // Each test( … ) in the file, up to the next one, calls a11yAuditChecked().
      const tests = example.test.split(/^\s*test\(/m).slice(1)
      tests.forEach((body, index) => {
        if (!body.includes('a11yAuditChecked(')) unaudited.push(`${name}, test ${index + 1}`)
      })
    }
    assert.deepEqual(unaudited, [], 'call a11yAuditChecked() at the end of these tests')
  })

  test('every file in a folder here shows with an example that imports it', async function (assert) {
    const shown = new Set<string>()
    for (const name of exampleNames()) {
      for (const file of (await loadExample(name))!.files) shown.add(file.path)
    }
    const unshown = folderFiles.filter(path => !shown.has(path))
    assert.deepEqual(unshown, [], 'no example imports these, so no Template tab shows them')
  })
})
