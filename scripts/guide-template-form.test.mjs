// The guide shows the template form first (ADR 0028). No guide example builds a table in JS,
// except the example of the Engine API page. A guide page shows `constructTable(` only on the
// Engine API page and in the API reference of the packages.
import assert from 'node:assert/strict'
import { readFileSync, readdirSync } from 'node:fs'
import { join, relative } from 'node:path'
import { describe, it } from 'node:test'

const root = new URL('..', import.meta.url).pathname
const examples = join(root, 'docs-app', 'app', 'examples')
const templates = join(root, 'docs-app', 'app', 'templates')

/** The files under `dir` with one of the extensions, as paths relative to `dir`. */
function filesIn(dir, extensions) {
  return readdirSync(dir, { recursive: true, withFileTypes: true })
    .filter(entry => entry.isFile() && extensions.some(ext => entry.name.endsWith(ext)))
    .map(entry => relative(dir, join(entry.parentPath, entry.name)))
    .sort()
}

const callers = (dir, files) =>
  files.filter(file => readFileSync(join(dir, file), 'utf8').includes('constructTable('))

describe('the guide shows the template form', () => {
  it('only the example of the Engine API page calls constructTable', () => {
    const found = callers(examples, filesIn(examples, ['.gts', '.ts']))
    assert.deepEqual(found, ['features-engine-api.gts'])
  })

  it('only the Engine API page and the API reference show constructTable', () => {
    const found = callers(templates, filesIn(templates, ['.md'])).filter(
      page => !page.startsWith('reference/'),
    )
    assert.deepEqual(found, ['features/engine-api.md'])
  })
})
