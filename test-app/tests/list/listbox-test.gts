// LatticeList @role="listbox": the APG listbox pattern (one tab stop, arrows, Home, End,
// typeahead, Space to select, Shift+arrows to extend), and the held active option.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import {
  click,
  find,
  findAll,
  focus,
  render,
  scrollTo,
  settled,
  triggerKeyEvent,
  waitUntil,
} from '@ember/test-helpers'
import { tracked } from '@glimmer/tracking'
import { LatticeList } from '@ember-lattice/ember'
import ListStyles from 'test-app/list/list-styles'
import { MessageText, makeMessages, messageId } from 'test-app/list/fixtures'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'

class Selection {
  @tracked selected = new Set<string>()
  changes: string[][] = []
  onChange = (next: Set<string>) => {
    this.changes.push([...next].sort())
    this.selected = next
  }
}

const option = (id: string) => `.lt-list-item[data-item-id="${id}"]`
// triggerKeyEvent takes only key names that start with a capital, so a typed character is sent
// as a plain KeyboardEvent.
const press = async (id: string, key: string, modifiers: KeyboardEventInit = {}) => {
  if (key.length > 1 || key === ' ') return triggerKeyEvent(option(id), 'keydown', key, modifiers)
  find(option(id))!.dispatchEvent(
    new KeyboardEvent('keydown', { key, bubbles: true, cancelable: true, ...modifiers }),
  )
  await settled()
}

module('List | listbox', function (hooks) {
  setupRenderingTest(hooks)

  test('options have one tab stop and aria-selected from @selection', async function (assert) {
    const items = makeMessages(100)
    const selected = new Set(['m1'])
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @role="listbox"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @selection={{selected}}
          as |item|
        >
          <MessageText @message={{item}} />
        </LatticeList>
      </template>,
    )
    assert.dom('.lt-list').hasAttribute('role', 'listbox').doesNotHaveAria('multiselectable')
    assert.dom(option('m0')).hasAttribute('role', 'option').hasAria('selected', 'false')
    assert.dom(option('m1')).hasAria('selected', 'true')
    assert.strictEqual(findAll('.lt-list [tabindex="0"]').length, 1, 'one tab stop')
    assert.dom(option('m0')).hasAttribute('tabindex', '0')
    assert.dom(option('m1')).hasAttribute('tabindex', '-1')
    await a11yAuditChecked()
  })

  test('arrows, Home and End move the focus; the active option is held', async function (assert) {
    const items = makeMessages(200)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @role="listbox"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageText @message={{item}} />
        </LatticeList>
      </template>,
    )
    await focus(option('m0'))
    await press('m0', 'ArrowDown')
    assert.dom(option('m1')).isFocused().hasAttribute('tabindex', '0')
    assert.dom(option('m0')).hasAttribute('tabindex', '-1')
    await press('m1', 'ArrowUp')
    assert.dom(option('m0')).isFocused()
    await press('m0', 'ArrowUp')
    assert.dom(option('m0')).isFocused('ArrowUp on the first option stays')

    await press('m0', 'End')
    await waitUntil(() => document.activeElement === find(option('m199')))
    assert.dom(option('m199')).isFocused('End goes to the last option')
    await press('m199', 'Home')
    await waitUntil(() => document.activeElement === find(option('m0')))
    assert.dom(option('m0')).isFocused('Home goes to the first option')

    const element = find(option('m0'))
    await scrollTo('.lt-list-scroller', 0, 8000)

    assert.dom(option('m0')).hasAttribute('data-held', '', 'the active option is held')
    assert.strictEqual(find(option('m0')), element, 'it keeps its element')
    assert.dom(option('m0')).isFocused('and its focus')
    await a11yAuditChecked()
  })

  test('single select: Space and click select one option', async function (assert) {
    const items = makeMessages(20)
    const selection = new Selection()
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @role="listbox"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @selection={{selection.selected}}
          @onSelectionChange={{selection.onChange}}
          as |item|
        >
          <MessageText @message={{item}} />
        </LatticeList>
      </template>,
    )
    await focus(option('m0'))
    await press('m0', ' ')
    assert.dom(option('m0')).hasAria('selected', 'true')
    await press('m0', 'ArrowDown')
    await press('m1', ' ')
    assert.deepEqual(selection.changes, [['m0'], ['m1']])
    await click(option('m3'))
    assert.dom(option('m3')).isFocused().hasAria('selected', 'true')
    assert.dom(option('m1')).hasAria('selected', 'false')
    await a11yAuditChecked()
  })

  test('multi select: Space toggles, Shift+arrows extend, Ctrl+A selects all', async function (assert) {
    const items = makeMessages(20)
    const selection = new Selection()
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @role="listbox"
          @multiselect={{true}}
          @getItemId={{messageId}}
          @estimateSize={{50}}
          @selection={{selection.selected}}
          @onSelectionChange={{selection.onChange}}
          as |item|
        >
          <MessageText @message={{item}} />
        </LatticeList>
      </template>,
    )
    assert.dom('.lt-list').hasAria('multiselectable', 'true')
    await focus(option('m0'))
    await press('m0', ' ')
    await press('m0', 'ArrowDown', { shiftKey: true })
    await press('m1', 'ArrowDown', { shiftKey: true })
    assert.dom(option('m2')).isFocused()
    assert.deepEqual(selection.changes.at(-1), ['m0', 'm1', 'm2'])
    await press('m2', ' ')
    assert.deepEqual(selection.changes.at(-1), ['m0', 'm1'], 'Space toggles')
    await press('m2', 'a', { ctrlKey: true })
    assert.strictEqual(selection.changes.at(-1)?.length, 20, 'Ctrl+A selects all')
    await a11yAuditChecked()
  })

  test('typeahead moves to the next option that starts with the typed text', async function (assert) {
    const items = makeMessages(20)
    await render(
      <template>
        <ListStyles />
        <LatticeList
          @items={{items}}
          @label="Messages"
          @role="listbox"
          @getItemId={{messageId}}
          @estimateSize={{50}}
          as |item|
        >
          <MessageText @message={{item}} />
        </LatticeList>
      </template>,
    )
    await focus(option('m0'))
    for (const key of 'message 4') {
      const id = document.activeElement?.getAttribute('data-item-id') ?? 'm0'
      await press(id, key)
    }
    assert.dom(option('m4')).isFocused()
    await a11yAuditChecked()
  })
})
