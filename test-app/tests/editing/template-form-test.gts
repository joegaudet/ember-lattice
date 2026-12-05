// Editing in the template form (ADR 0028): the editing args of `<g.Column>` and its `<:editor>`
// block. The editor of the block renders in `.lt-overlay`, as the editor of `@editing` does.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { fillIn, find, focus, render, triggerKeyEvent } from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridRow } from '@ember-lattice/ember'
import { EditController } from '@ember-lattice/editing'

interface Item {
  id: string
  name: string
  size: string
}

const cell = (row: number, column: string) =>
  find(`.lt-body .lt-row[aria-rowindex="${row + 2}"] > [data-column-id="${column}"]`)!
const key = (target: Element, k: string) => triggerKeyEvent(target, 'keydown', k)

class Items {
  @tracked rows: Item[] = [
    { id: 'a', name: 'Item 0', size: 'S' },
    { id: 'b', name: 'Item 1', size: 'M' },
  ]

  save = (row: GridRow, columnId: string, value: unknown) => {
    this.rows = this.rows.map(item =>
      item === row.original ? { ...item, [columnId]: value } : item,
    )
  }
}

const valueOf = (event: Event) => (event.target as HTMLInputElement).value
const textOf = (value: unknown) => String(value ?? '')

module('Editing | template form', function (hooks) {
  setupRenderingTest(hooks)

  test('@editor on <g.Column> makes the column editable with that control', async function (assert) {
    const items = new Items()
    const editing = new EditController({ onCellEdit: items.save })
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          as |g|
        >
          <g.Column @id="name" @label="Name" @editor="input" />
          <g.Column @id="size" @label="Size" />
        </LatticeGrid>
      </template>,
    )
    await focus(cell(0, 'size'))
    await key(cell(0, 'size'), 'Enter')
    assert.dom('.lt-overlay .lt-editor').doesNotExist('a column with no editor is not editable')

    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    assert.dom('.lt-overlay .lt-editor .fw-control').hasValue('Item 0')
    await fillIn('.lt-overlay .lt-editor .fw-control', 'Renamed')
    await key(find('.lt-overlay .lt-editor .fw-control')!, 'Enter')
    assert.dom(cell(0, 'name')).hasText('Renamed', 'the new @data shows')
    await a11yAuditChecked()
  })

  test('an <:editor> block renders the editor of its column in the overlay', async function (assert) {
    const items = new Items()
    const editing = new EditController({ onCellEdit: items.save })
    await render(
      <template>
        <LatticeGrid
          @data={{items.rows}}
          @label="Items"
          @rowHeight={{32}}
          @editing={{editing}}
          as |g|
        >
          <g.Column @id="name" @label="Name" @editor="input" />
          <g.Column @id="size" @label="Size">
            <:editor as |e|>
              <input
                id={{e.id}}
                class="size-editor"
                aria-label={{e.label}}
                value={{textOf e.value}}
                {{on "input" (fnOf e.onChange)}}
              />
            </:editor>
          </g.Column>
        </LatticeGrid>
      </template>,
    )
    await focus(cell(1, 'size'))
    await key(cell(1, 'size'), 'Enter')
    assert.dom('.lt-overlay .lt-editor input.size-editor').hasValue('M').hasAria('label', 'Size')
    assert.dom('.lt-overlay .lt-editor .fw-control').doesNotExist('the block replaces the editor')
    await fillIn('.size-editor', 'XL')
    await key(find('.size-editor')!, 'Enter')
    assert.dom(cell(1, 'size')).hasText('XL')

    await focus(cell(0, 'name'))
    await key(cell(0, 'name'), 'Enter')
    assert.dom('.lt-overlay .lt-editor .fw-control').exists('other columns keep their editor')
    assert.dom('.size-editor').doesNotExist()
    await a11yAuditChecked()
  })
})

/** An input listener that gives the value to the editor. */
function fnOf(onChange: (value: unknown) => void) {
  return (event: Event) => onChange(valueOf(event))
}
