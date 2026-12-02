// Rich select: the combobox editor with a filtered, virtualized list (APG combobox pattern).
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { click, fillIn, find, findAll, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import type { TOC } from '@ember/component/template-only'
import { constructTable } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { EditController, RichSelect } from '@ember-lattice/editing'
import { editFeatures } from 'test-app/editing/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

const MANY = Array.from({ length: 1000 }, (_, i) => `Option ${i}`)
const combobox = '[role="combobox"]'
const active = () => {
  const id = find(combobox)!.getAttribute('aria-activedescendant')
  return id ? document.getElementById(id) : null
}

class Holder {
  @tracked value: unknown = null
}

const text = (option: unknown) => String(option)

const Bold: TOC<{ Args: { option: unknown; active: boolean } }> = <template>
  <b class="custom-item" data-active={{if @active "yes"}}>{{text @option}}</b>
</template>

module('Editing | rich select', function (hooks) {
  setupRenderingTest(hooks)

  test('a virtualized listbox: the keys move the value; a typed text filters the list', async function (assert) {
    const h = new Holder()
    const onChange = (v: unknown) => (h.value = v)
    await render(
      <template>
        <RichSelect
          @id="pick"
          @name="pick"
          @type="custom"
          @value={{h.value}}
          @onChange={{onChange}}
          @options={{MANY}}
          aria-label="Pick"
        />
      </template>,
    )
    const listId = find(combobox)!.getAttribute('aria-controls')!
    assert.dom(combobox).hasAttribute('aria-expanded', 'true').hasAria('autocomplete', 'list')
    assert.dom(`#${listId}`).hasAttribute('role', 'listbox')
    assert.ok(findAll('[role="option"]').length < 40, 'only a window of the options renders')
    assert.dom('[role="option"]').hasAria('setsize', '1000').hasAria('posinset', '1')
    await focus(combobox)
    await triggerKeyEvent(combobox, 'keydown', 'ArrowDown')
    assert.strictEqual(h.value, 'Option 0')
    await triggerKeyEvent(combobox, 'keydown', 'ArrowDown')
    assert.strictEqual(h.value, 'Option 1')
    assert.dom(active()!).hasText('Option 1').hasAria('selected', 'true')
    await triggerKeyEvent(combobox, 'keydown', 'End')
    assert.strictEqual(h.value, 'Option 999')
    assert.dom(active()!).hasText('Option 999', 'the last option scrolls into the window')
    await fillIn(combobox, 'option 99')
    assert.strictEqual(h.value, 'Option 99', 'the first match is the value (typeahead)')
    assert.dom('[role="option"]').hasAria('setsize', '11', 'the list shows the matches')
    await click(findAll('[role="option"]')[2]!)
    assert.strictEqual(h.value, 'Option 991')
    await a11yAuditChecked()
  })

  test('async values from @search, and a custom item component', async function (assert) {
    const h = new Holder()
    const onChange = (v: unknown) => (h.value = v)
    const searches: string[] = []
    const search = (text: string) => {
      searches.push(text)
      return Promise.resolve(MANY.filter(o => o.endsWith(text)).slice(0, 5))
    }
    await render(
      <template>
        <RichSelect
          @id="pick"
          @name="pick"
          @type="custom"
          @value={{h.value}}
          @onChange={{onChange}}
          @search={{search}}
          @item={{Bold}}
          aria-label="Pick"
        />
      </template>,
    )
    await fillIn(combobox, '7')
    assert.deepEqual(searches, ['', '7'])
    assert.deepEqual(
      findAll('[role="option"] .custom-item').map(el => el.textContent?.trim()),
      ['Option 7', 'Option 17', 'Option 27', 'Option 37', 'Option 47'],
    )
    await triggerKeyEvent(combobox, 'keydown', 'ArrowDown')
    assert.dom('[data-active="yes"]').hasText('Option 17', 'the item gets @active')
    assert.strictEqual(h.value, 'Option 17')
    await a11yAuditChecked()
  })

  test('in the grid: Enter opens it, ArrowDown picks, Enter commits', async function (assert) {
    let data = [{ id: 'a', status: 'open' }]
    const columns: Array<ColumnDef<typeof editFeatures, { id: string; status: string }>> = [
      {
        id: 'status',
        header: 'Status',
        accessorKey: 'status',
        meta: { lattice: { editor: RichSelect, options: ['open', 'held', 'closed'] } },
      },
    ]
    const table = constructTable({
      features: editFeatures,
      columns,
      data,
      getRowId: row => row.id,
    })
    const editing = new EditController({
      onCellEdit: (row, columnId, value) => {
        data = data.map(d => (d.id === row.id ? { ...d, [columnId]: value } : d))
        table.setOptions(old => ({ ...old, data }))
        return Promise.resolve()
      },
    })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    const cell = '.lt-body [data-column-id="status"]'
    await focus(cell)
    await triggerKeyEvent(cell, 'keydown', 'Enter')
    assert.dom(`.lt-overlay ${combobox}`).hasAria('label', 'Status')
    assert.dom(active()!).hasText('open', 'the current value is active')
    await triggerKeyEvent(combobox, 'keydown', 'ArrowDown')
    await a11yAuditChecked()
    await triggerKeyEvent(combobox, 'keydown', 'Enter')
    assert.dom(cell).hasText('held')
  })
  test('in the grid: the CellEditor gives meta.lattice.search and optionComponent to RichSelect', async function (assert) {
    const searches: string[] = []
    const search = (text: string) => {
      searches.push(text)
      return Promise.resolve(MANY.filter(o => o.endsWith(text)).slice(0, 3))
    }
    const columns: Array<ColumnDef<typeof editFeatures, { id: string; pick: string }>> = [
      {
        id: 'pick',
        header: 'Pick',
        accessorKey: 'pick',
        meta: { lattice: { editor: RichSelect, search, optionComponent: Bold } },
      },
    ]
    const table = constructTable({
      features: editFeatures,
      columns,
      data: [{ id: 'a', pick: 'Option 1' }],
      getRowId: row => row.id,
    })
    const editing = new EditController({ onCellEdit: () => Promise.resolve() })
    await render(
      <template>
        <LatticeGrid @table={{table}} @label="Items" @rowHeight={{32}} @editing={{editing}} />
      </template>,
    )
    const cell = '.lt-body [data-column-id="pick"]'
    await focus(cell)
    await triggerKeyEvent(cell, 'keydown', 'Enter')
    await fillIn(`.lt-overlay ${combobox}`, '9')
    assert.deepEqual(searches, ['', '9'], 'the grid editor calls meta.lattice.search')
    assert.deepEqual(
      findAll('.lt-overlay [role="option"] .custom-item').map(el => el.textContent?.trim()),
      ['Option 9', 'Option 19', 'Option 29'],
      'each option renders with meta.lattice.optionComponent',
    )
    await a11yAuditChecked()
  })
})
