import { module, test } from 'qunit'
import { indexPackage, type Reflection } from 'docs-app/api-reference'

const MODULE = 2
const VARIABLE = 32
const FUNCTION = 64
const CLASS = 128
const INTERFACE = 256
const TYPE_ALIAS = 2097152
const REFERENCE = 4194304

/**
 * A package as the guide's TypeDoc JSON has it after api-docs.mjs: one module for each entry
 * point of its `exports`, named for its subpath (`index` for the package itself).
 */
const project: Reflection = {
  id: 0,
  name: 'pkg',
  kind: 1,
  children: [
    {
      id: 1,
      name: 'index',
      kind: MODULE,
      children: [
        {
          id: 2,
          name: 'Render',
          kind: CLASS,
          extendedTypes: [
            {
              type: 'reference',
              name: 'default',
              package: '@glimmer/component',
              typeArguments: [{ type: 'reference', name: 'RenderSignature', target: 3 }],
            },
          ],
          comment: { summary: [{ kind: 'text', text: 'Renders a spec.\n\nMore.' }] },
        },
        { id: 3, name: 'RenderSignature', kind: INTERFACE },
        { id: 4, name: 'defineRegistry', kind: FUNCTION },
        {
          id: 5,
          name: 'Confirm',
          kind: VARIABLE,
          type: { type: 'reference', name: 'TOC', typeArguments: [] },
        },
        { id: 6, name: 'Registry', kind: TYPE_ALIAS },
        { id: 7, name: 'messages', kind: VARIABLE, type: { type: 'reflection' } },
      ],
    },
    {
      id: 10,
      name: 'test-support',
      kind: MODULE,
      children: [
        {
          id: 11,
          name: 'RenderHarness',
          kind: CLASS,
          extendedTypes: [{ type: 'reference', name: 'Harness', target: 12 }],
        },
        { id: 12, name: 'Harness', kind: CLASS },
        // A re-export of the main entry: its docs are where it is declared.
        { id: 13, name: 'Render', kind: REFERENCE, target: 2 },
      ],
    },
  ],
}

module('Unit | indexPackage', function () {
  const modules = indexPackage('@ember-lattice/ember', project)
  const byId = Object.fromEntries(modules.map(entry => [entry.id, entry]))

  test('one module for each entry point, the package itself first', function (assert) {
    assert.deepEqual(
      modules.map(entry => entry.id),
      ['index', 'test-support'],
    )
    assert.strictEqual(byId['index']!.importFrom, '@ember-lattice/ember')
    assert.strictEqual(byId['test-support']!.importFrom, '@ember-lattice/ember/test-support')
  })

  test('the kinds sort components first, and a component finds its signature', function (assert) {
    const exports = byId['index']!.exports
    assert.deepEqual(
      exports.map(entry => `${entry.kind} ${entry.name}`),
      [
        'component Confirm',
        'component Render',
        'function defineRegistry',
        'interface RenderSignature',
        'type Registry',
        'constant messages',
      ],
    )
    const render = exports.find(entry => entry.name === 'Render')!
    assert.deepEqual(render.signature, { module: 'index', name: 'RenderSignature' })
    assert.strictEqual(render.summary, 'Renders a spec.')
  })

  test('a class names its base, and a re-export points at its declaration', function (assert) {
    const exports = byId['test-support']!.exports
    const harness = exports.find(entry => entry.name === 'RenderHarness')!
    assert.strictEqual(harness.extends, 'Harness')
    const render = exports.find(entry => entry.name === 'Render')!
    assert.strictEqual(render.module, 'index', 'Kolay finds it in the main entry')
    assert.strictEqual(render.kind, 'component')
  })

  test('a package with no entry modules has none to list', function (assert) {
    assert.deepEqual(indexPackage('pkg', { id: 0, name: 'pkg', kind: 1 }), [])
  })
})
