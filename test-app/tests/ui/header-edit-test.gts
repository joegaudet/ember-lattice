// Header edit: `EditableHeader` in the header label slot of a grid column renames the column.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { render } from '@ember/test-helpers'
import type { TOC } from '@ember/component/template-only'
import { ember } from '@harnessed-ts/ember'
import {
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridColumns } from '@ember-lattice/ember'
import { EditableHeader } from '@ember-lattice/ui'
import { EditableHeaderHarness, GridHarness } from '@ember-lattice/test-support'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { setupPageSurface } from './page-surface.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

interface Person {
  name: string
}

const people: Person[] = [{ name: 'Ada' }, { name: 'Ben' }]

/** One Name column: the user can sort it, and its header label is an `EditableHeader`. */
const NameColumn: TOC<{ Args: { g: GridColumns<Person>; renames: string[] } }> = <template>
  <@g.Column
    @id="name"
    @label="Name"
    @sortFn="basic"
    @sortable={{true}}
    @headerLabel={{EditableHeader}}
    @onRename={{renameInto @renames}}
  />
</template>

/** The `@onRename` of the Name column: it records each rename in `renames`. */
function renameInto(renames: string[]) {
  return (id: string, name: string) => void renames.push(`${id}=${name}`)
}

function harnesses() {
  const grid = GridHarness.named(ember(), 'People')
  return { grid, header: EditableHeaderHarness.named(ember(), 'Name', grid) }
}

module('UI | header edit', function (hooks) {
  setupRenderingTest(hooks)
  setupPageSurface(hooks)

  test('the button opens an input; Enter renames, and the grid does not sort', async function (assert) {
    const renames: string[] = []
    await render(
      <template>
        <LatticeGrid @data={{people}} @features={{features}} @label="People" as |g|>
          <NameColumn @g={{g}} @renames={{renames}} />
        </LatticeGrid>
      </template>,
    )
    const { grid, header } = harnesses()
    assert.strictEqual(await header.count(), 1)
    assert.false(await header.isTabStop(), 'the grid has one tab stop')
    assert.strictEqual(await header.label(), 'Name', 'it shows the label')
    assert.false(await header.hasHeaderSlot(), 'it is the label, not a slot after it')
    await header.open()
    assert.true(await header.isInputFocused())
    assert.strictEqual(await header.draft(), 'Name')
    assert.strictEqual(await header.label(), null, 'the input replaces the label')
    await header.type('Full name')
    await header.commit()
    assert.deepEqual(renames, ['name=Full name'])
    assert.false(await header.isEditing(), 'Enter closes the input')
    assert.true(await header.isButtonFocused(), 'the focus goes back to the button')
    assert.strictEqual(
      await grid.headers().first().sort(),
      'none',
      'no click or key reached the sort',
    )
    await a11yAuditChecked()
  })

  test('Escape and an empty name do not rename', async function (assert) {
    const renames: string[] = []
    await render(
      <template>
        <LatticeGrid @data={{people}} @features={{features}} @label="People" as |g|>
          <NameColumn @g={{g}} @renames={{renames}} />
        </LatticeGrid>
      </template>,
    )
    const { header } = harnesses()
    await header.openWithKey('F2')
    assert.true(await header.isInputFocused(), 'F2 opens the input')
    await header.type('Other')
    await header.cancel()
    assert.false(await header.isEditing())
    await header.open()
    await header.type('  ')
    await header.commit()
    assert.deepEqual(renames, [], 'nothing is renamed')
    await a11yAuditChecked()
  })
})
