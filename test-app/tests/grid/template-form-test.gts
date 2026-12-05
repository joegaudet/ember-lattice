// LatticeGrid in the template form (ADR 0028): `@data` and the `<g.Column>` declarations. The
// grid makes and owns the table. The first render has the headers, a tracked change needs no
// `setOptions`, and no render writes tracked state that it has read.
import { module, test } from 'qunit'
import { setupRenderingTest } from 'ember-qunit'
import { tracked } from '@glimmer/tracking'
import { hash } from '@ember/helper'
import {
  click,
  find,
  findAll,
  render,
  resetOnerror,
  rerender,
  settled,
  setupOnerror,
} from '@ember/test-helpers'
import { a11yAuditChecked } from '../helpers/a11y-audit-checked.ts'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridState } from '@ember-lattice/ember'
import { warn } from '@ember/debug'
import { constructTable } from '@ember-lattice/core'
import { features } from 'test-app/grid/fixtures'

interface Order {
  id: string
  customer: string
  total: number
}

const orders = (count: number): Order[] =>
  Array.from({ length: count }, (_, i) => ({
    id: `o${i}`,
    customer: `Customer ${i}`,
    total: i * 10,
  }))

const headerTexts = () =>
  findAll('.lt-header-row:last-child .lt-header-cell .lt-header-label').map(h =>
    h.textContent?.trim(),
  )
const headerIds = () =>
  findAll('.lt-header-row:last-child .lt-header-cell').map(h => h.getAttribute('data-column-id'))
const cellText = (rowIndex: number, id: string) =>
  find(
    `.lt-body .lt-row[aria-rowindex="${rowIndex}"] [data-column-id="${id}"]`,
  )?.textContent?.trim()
const header = (id: string) => `.lt-header-cell[data-column-id="${id}"]`

/** Collects the backtracking errors of the development build. */
function watchErrors() {
  const errors: string[] = []
  const onError = (event: ErrorEvent) => errors.push(event.message)
  window.addEventListener('error', onError)
  return {
    errors,
    stop: () => window.removeEventListener('error', onError),
  }
}

const money = (value: unknown) => `$${String(value)}`

/** The console warnings of the grid that `fn` causes. */
async function warningsOf(fn: () => Promise<void>) {
  const found: string[] = []
  const original = console.warn
  console.warn = (...args: unknown[]) => found.push(args.map(String).join(' '))
  try {
    await fn()
  } finally {
    console.warn = original
  }
  return found.filter(text => text.includes('LatticeGrid'))
}

module('Grid | template form', function (hooks) {
  setupRenderingTest(hooks)

  hooks.afterEach(() => resetOnerror())

  test('the first render has the headers and the rows, in template order', async function (assert) {
    const data = orders(5)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="id" @label="Order" />
          <g.Column @id="customer" @label="Customer" />
          <g.Column @id="total" @label="Total" @format={{money}} @align="end" />
        </LatticeGrid>
      </template>,
    )
    assert.deepEqual(headerTexts(), ['Order', 'Customer', 'Total'])
    assert.dom('.lt-grid').hasAria('colcount', '3').hasAria('rowcount', '6')
    assert.strictEqual(cellText(3, 'customer'), 'Customer 1')
    assert.strictEqual(cellText(3, 'total'), '$10', '@format gives the text')
    assert.dom('.lt-grid-root').exists()
    assert.strictEqual(
      document.querySelector('#ember-testing')?.firstElementChild?.className,
      'lt-grid-root',
      'the declarations render no element',
    )
    await a11yAuditChecked()
  })

  test('@field and @value read the data row', async function (assert) {
    const data = orders(3)
    const doubled = (row: Order) => row.total * 2
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="who" @label="Who" @field="customer" />
          <g.Column @id="double" @label="Double" @value={{doubled}} />
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(cellText(4, 'who'), 'Customer 2')
    assert.strictEqual(cellText(4, 'double'), '40')
    await a11yAuditChecked()
  })

  test('a new @data array shows, with no setOptions call', async function (assert) {
    class Model {
      @tracked rows = orders(2)
    }
    const model = new Model()
    await render(
      <template>
        <LatticeGrid @data={{model.rows}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer" />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid').hasAria('rowcount', '3')
    model.rows = [...model.rows, { id: 'new', customer: 'Added', total: 0 }]
    await settled()
    assert.dom('.lt-grid').hasAria('rowcount', '4')
    assert.strictEqual(cellText(4, 'customer'), 'Added')
    await a11yAuditChecked()
  })

  test('@getRowId gives the row ID from the data row', async function (assert) {
    const data = orders(2)
    const byId = (row: Order) => `order-${row.id}`
    await render(
      <template>
        <LatticeGrid @data={{data}} @getRowId={{byId}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer" />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-body .lt-row[aria-rowindex="2"]').hasAttribute('data-row-id', 'order-o0')
    await a11yAuditChecked()
  })

  test('a <:cell> block renders the cell, with the value and the data row', async function (assert) {
    const data = orders(3)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer" />
          <g.Column @id="total" @label="Total">
            <:cell as |c|><strong class="total">{{c.text}} for {{c.data.customer}}</strong></:cell>
          </g.Column>
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(cellText(4, 'total'), '20 for Customer 2')
    assert.dom('.lt-body .lt-row[aria-rowindex="4"] [data-column-id="total"] strong.total').exists()
    assert.strictEqual(
      findAll('.lt-body [data-column-id="customer"] strong').length,
      0,
      'only the column of the block renders it',
    )
    await a11yAuditChecked()
  })

  test('the <:cell> block of a full column renders again for a new row; a cheap one keeps its slot', async function (assert) {
    class Model {
      @tracked rows = orders(2)
    }
    const model = new Model()
    const byId = (row: Order) => row.id
    await render(
      <template>
        <LatticeGrid
          @data={{model.rows}}
          @getRowId={{byId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <g.Column @id="customer" @label="Customer">
            <:cell as |c|><span class="full">{{c.text}}</span></:cell>
          </g.Column>
          <g.Column @id="total" @label="Total" @cellKind="cheap">
            <:cell as |c|><span class="cheap">{{c.text}}</span></:cell>
          </g.Column>
        </LatticeGrid>
      </template>,
    )
    const full = find('.lt-row[aria-rowindex="2"] .full')
    const cheap = find('.lt-row[aria-rowindex="2"] .cheap')
    model.rows = [{ id: 'x', customer: 'Other', total: 5 }, ...model.rows.slice(1)]
    await settled()
    const row = '.lt-row[aria-rowindex="2"]'
    assert.dom(`${row} .full`).hasText('Other')
    assert.dom(`${row} .cheap`).hasText('5')
    assert.notStrictEqual(find(`${row} .full`), full, 'a full cell is keyed by row ID')
    assert.strictEqual(find(`${row} .cheap`), cheap, 'a cheap cell reuses its element')
    await a11yAuditChecked()
  })

  test('a full block cell keeps the anchor of its slot: a new row renders the block again in it', async function (assert) {
    class Model {
      @tracked rows = orders(2)
    }
    const model = new Model()
    const byId = (row: Order) => row.id
    await render(
      <template>
        <LatticeGrid
          @data={{model.rows}}
          @getRowId={{byId}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <g.Column @id="customer" @label="Customer">
            <:cell as |c|><span class="full">{{c.text}}</span></:cell>
          </g.Column>
        </LatticeGrid>
      </template>,
    )
    const first = '.lt-body .lt-row[aria-rowindex="2"]'
    const second = '.lt-body .lt-row[aria-rowindex="3"]'
    const anchor = find(`${first} .lt-cell-block`)
    const block = find(`${first} .full`)

    model.rows = [{ id: 'x', customer: 'Other', total: 5 }, ...model.rows.slice(1)]
    await settled()
    assert.dom(`${first} .full`).hasText('Other')
    assert.notStrictEqual(find(`${first} .full`), block, 'the block renders again for the new row')
    assert.strictEqual(find(`${first} .lt-cell-block`), anchor, 'the anchor element stays')
    assert.dom(`${first} .full`).exists({ count: 1 }, 'the block of the old row is gone')

    model.rows = [...model.rows].reverse()
    await settled()
    assert.dom(`${first} .full`).hasText('Customer 1', 'a row that changes slot')
    assert.dom(`${second} .full`).hasText('Other')
    assert.dom(`${first} .full`).exists({ count: 1 })
    assert.dom(`${second} .full`).exists({ count: 1 })
    assert.strictEqual(find(`${first} .lt-cell-block`), anchor, 'the slot keeps its anchor')
    await a11yAuditChecked()
  })

  test('<:header> replaces the label, and <:headerEnd> comes after it', async function (assert) {
    const data = orders(2)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer">
            <:header as |h|><em>{{h.label}}!</em></:header>
          </g.Column>
          <g.Column @id="total" @label="Total">
            <:headerEnd as |h|><button type="button" class="menu">Menu of
                {{h.column.id}}</button></:headerEnd>
          </g.Column>
        </LatticeGrid>
      </template>,
    )
    assert.dom(`${header('customer')} .lt-header-label em`).hasText('Customer!')
    assert.dom(`${header('total')} .lt-header-label`).hasText('Total')
    assert.dom(`${header('total')} .lt-header-slot button.menu`).hasText('Menu of total')
    assert.dom(header('total')).hasAria('label', 'Total', 'a header with a control has a name')
    assert.dom(`${header('customer')} .lt-header-slot`).doesNotExist()
    await a11yAuditChecked()
  })

  test('a column that an {{#if}} adds takes its template place, and the sort and width stay', async function (assert) {
    class Model {
      @tracked showCustomer = false
    }
    const model = new Model()
    const data = orders(5)
    const watch = watchErrors()
    try {
      await render(
        <template>
          <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
            <g.Column @id="id" @label="Order" @size={{90}} />
            {{#if model.showCustomer}}
              <g.Column @id="customer" @label="Customer" />
            {{/if}}
            <g.Column @id="total" @label="Total" @sortable={{true}} @size={{120}} />
          </LatticeGrid>
        </template>,
      )
      assert.deepEqual(headerIds(), ['id', 'total'])
      await click(header('total'))
      assert.dom(header('total')).hasAria('sort', 'descending')

      model.showCustomer = true
      await settled()
      assert.deepEqual(headerIds(), ['id', 'customer', 'total'], 'the template order')
      assert.dom(header('total')).hasAria('sort', 'descending', 'the sort stays')
      assert.dom(header('total')).hasStyle({ width: '120px' })
      assert.strictEqual(cellText(2, 'total'), '40')

      model.showCustomer = false
      await settled()
      assert.deepEqual(headerIds(), ['id', 'total'], 'a removed declaration removes its column')
    } finally {
      watch.stop()
    }
    assert.deepEqual(watch.errors, [], 'no backtracking error')
    await a11yAuditChecked()
  })

  test('two columns with one ID fail with a clear message', async function (assert) {
    assert.expect(1)
    const data = orders(2)
    setupOnerror(error => {
      assert.true(
        String((error as Error).message).includes('two columns have the ID "customer"'),
        'the message names the ID',
      )
    })
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer" />
          <g.Column @id="customer" @label="Again" />
        </LatticeGrid>
      </template>,
    )
  })

  test('@table and @data together fail', async function (assert) {
    assert.expect(1)
    const table = constructTable({ features, data: [], columns: [] })
    const data = orders(1)
    setupOnerror(error => {
      assert.true(String((error as Error).message).includes('give @table or @data, not both'))
    })
    await render(
      <template><LatticeGrid @table={{table}} @data={{data}} @label="Orders" /></template>,
    )
  })

  test('<g.ColumnGroup> gives a group header row', async function (assert) {
    const data = orders(2)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="id" @label="Order" />
          <g.ColumnGroup @id="money" @label="Money" as |m|>
            <m.Column @id="total" @label="Total" />
            <m.Column @id="customer" @label="Customer">
              <:cell as |c|><i>{{c.text}}</i></:cell>
            </m.Column>
          </g.ColumnGroup>
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-header-row').exists({ count: 2 })
    assert.dom('.lt-header-row[aria-rowindex="1"] .lt-group-header').hasText('Money')
    assert
      .dom('.lt-header-row[aria-rowindex="1"] .lt-group-header')
      .hasAria('colspan', '2', 'the group spans its columns')
    assert.deepEqual(headerIds(), ['id', 'total', 'customer'])
    assert.dom('.lt-row[aria-rowindex="3"] [data-column-id="customer"] i').hasText('Customer 0')
    await a11yAuditChecked()
  })

  test('<g.SelectionColumn> and <g.RowNumberColumn> add the built-in columns', async function (assert) {
    const data = orders(3)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.RowNumberColumn />
          <g.SelectionColumn />
          <g.Column @id="customer" @label="Customer" />
        </LatticeGrid>
      </template>,
    )
    assert.dom('.lt-grid').hasAria('colcount', '3').hasAria('multiselectable', 'true')
    assert.dom('.lt-row[aria-rowindex="3"] [role="rowheader"]').hasText('2')
    assert.dom('.lt-row[aria-rowindex="3"] [role="checkbox"]').exists()
    await click('.lt-row[aria-rowindex="3"] [role="checkbox"]')
    assert.dom('.lt-row[aria-rowindex="3"]').hasAria('selected', 'true')
    await a11yAuditChecked()
  })

  test('@pinned and @hidden give the first pinning and visibility', async function (assert) {
    const data = orders(2)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer" />
          <g.Column @id="total" @label="Total" @hidden={{true}} />
          <g.Column @id="id" @label="Order" @pinned="start" />
        </LatticeGrid>
      </template>,
    )
    assert.deepEqual(headerIds(), ['id', 'customer'])
    assert.dom(header('id')).hasAttribute('data-pinned', 'start')
    await a11yAuditChecked()
  })

  test('a built-in column takes @pinned and @hidden', async function (assert) {
    const data = orders(2)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer" />
          <g.RowNumberColumn @hidden={{true}} />
          <g.Column @id="id" @label="Order" @pinned="start" />
          <g.SelectionColumn @pinned="start" />
        </LatticeGrid>
      </template>,
    )
    assert.deepEqual(headerIds(), ['id', '__lattice_select', 'customer'], 'template order')
    assert.dom(header('__lattice_select')).hasAttribute('data-pinned', 'start')
    await a11yAuditChecked()
  })

  test('@initialState, @state and @onStateChange', async function (assert) {
    const data = orders(5)
    class Model {
      @tracked state: GridState = { sorting: [{ id: 'total', desc: true }] }
    }
    const model = new Model()
    const seen: GridState[] = []
    const onStateChange = (state: GridState) => {
      seen.push(state)
      model.state = { sorting: state['sorting'] }
    }
    const initialState = { columnVisibility: { customer: false } }
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @label="Orders"
          @rowHeight={{32}}
          @initialState={{initialState}}
          @state={{model.state}}
          @onStateChange={{onStateChange}}
          as |g|
        >
          <g.Column @id="id" @label="Order" />
          <g.Column @id="customer" @label="Customer" />
          <g.Column @id="total" @label="Total" @sortable={{true}} />
        </LatticeGrid>
      </template>,
    )
    assert.deepEqual(headerIds(), ['id', 'total'], '@initialState hides a column')
    assert.dom(header('total')).hasAria('sort', 'descending', '@state gives the sort')
    await click(header('total'))
    assert.strictEqual(seen.length, 1, 'a click calls @onStateChange')
    assert.deepEqual(seen[0]?.['sorting'], [{ id: 'total', desc: false }], 'the next sort')
    assert.deepEqual(seen[0]?.['columnVisibility'], { customer: false }, 'with the whole state')
    assert.dom(header('total')).hasAria('sort', 'ascending', 'the app state shows')
    assert.strictEqual(cellText(2, 'total'), '0')

    model.state = { sorting: [] }
    await settled()
    assert.dom(header('total')).hasAria('sort', 'none', 'the app can change the state')
    await a11yAuditChecked()
  })

  test('sort and resize are opt-in on a column', async function (assert) {
    const data = orders(3)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer" />
          <g.Column @id="total" @label="Total" @sortable={{true}} @resizable={{true}} />
        </LatticeGrid>
      </template>,
    )
    await click(header('customer'))
    assert.dom(header('customer')).doesNotHaveAria('sort')
    assert.dom(`${header('customer')} .lt-resize-handle`).doesNotExist()
    assert.dom(`${header('total')} .lt-resize-handle`).exists()
    await a11yAuditChecked()
  })

  test('@tableOptions gives a table option that has no arg', async function (assert) {
    const data = orders(3)
    await render(
      <template>
        <LatticeGrid
          @data={{data}}
          @tableOptions={{hash enableSorting=false}}
          @label="Orders"
          @rowHeight={{32}}
          as |g|
        >
          <g.Column @id="total" @label="Total" @sortable={{true}} />
        </LatticeGrid>
      </template>,
    )
    await click(header('total'))
    assert.dom(header('total')).doesNotHaveAria('sort', 'the table option wins over the column')
    await a11yAuditChecked()
  })

  test('<:columns> holds the declarations when the grid has other named blocks', async function (assert) {
    const data = orders(2)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}}>
          <:columns as |g|>
            <g.Column @id="customer" @label="Customer">
              <:cell as |c|><b>{{c.text}}</b></:cell>
            </g.Column>
          </:columns>
          <:sideBar><aside aria-label="Tools">Tools</aside></:sideBar>
        </LatticeGrid>
      </template>,
    )
    assert.deepEqual(headerIds(), ['customer'])
    assert.dom('.lt-row[aria-rowindex="2"] b').hasText('Customer 0')
    assert.dom('aside').hasText('Tools')
    await a11yAuditChecked()
  })

  test('with no declarations, the grid makes a column for each key', async function (assert) {
    const data = orders(2)
    await render(
      <template><LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} /></template>,
    )
    await rerender()
    assert.deepEqual(headerTexts(), ['Id', 'Customer', 'Total'])
    await a11yAuditChecked()
  })

  test('the template form and the engine form make the same grid', async function (assert) {
    const data = orders(4)
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="id" @label="Order" @size={{80}} />
          <g.Column @id="total" @label="Total" @sortable={{true}} @align="end" />
        </LatticeGrid>
      </template>,
    )
    const template = find('.lt-grid-root')!.outerHTML

    const table = constructTable({
      features,
      data,
      columns: [
        {
          id: 'id',
          header: 'Order',
          accessorKey: 'id',
          size: 80,
          enableSorting: false,
          enableResizing: false,
        },
        {
          id: 'total',
          header: 'Total',
          accessorKey: 'total',
          enableSorting: true,
          enableResizing: false,
          meta: { lattice: { align: 'end' } },
        },
      ],
    })
    await render(
      <template><LatticeGrid @table={{table}} @label="Orders" @rowHeight={{32}} /></template>,
    )
    const engine = find('.lt-grid-root')!.outerHTML
    const ids = (html: string) => html.replace(/ember\d+|lt-\w+-\d+/g, '#')
    assert.strictEqual(ids(template), ids(engine))
  })

  test('in development, a column arg whose feature the grid does not have gives one warning', async function (assert) {
    const data = orders(3)
    const warnings = await warningsOf(async () => {
      await render(
        <template>
          <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
            <g.Column @id="customer" @label="Customer" @groupable={{true}} />
            <g.Column @id="total" @label="Total" @sortable={{true}} />
          </LatticeGrid>
        </template>,
      )
      await rerender()
    })
    const probe = async () => warn('LatticeGrid: probe', false, { id: 'test.probe' })
    const live = (await warningsOf(probe)).length === 1
    if (live) {
      assert.strictEqual(warnings.length, 1, warnings.join('\n'))
      assert.true(warnings[0]?.includes('@groupable'), 'the warning names the arg')
      assert.true(warnings[0]?.includes('columnGroupingFeature'), 'and the feature')
    } else {
      assert.deepEqual(warnings, [], 'a production Ember has no warning')
    }
    await a11yAuditChecked()
  })

  test('Glint checks @field and @value against the row type of @data', async function (assert) {
    const data: Order[] = orders(2)
    const totalOf = (row: Order) => row.total
    await render(
      <template>
        <LatticeGrid @data={{data}} @label="Orders" @rowHeight={{32}} as |g|>
          <g.Column @id="customer" @label="Customer" @field="customer" />
          <g.Column @id="sum" @label="Sum" @value={{totalOf}} />
          {{! @glint-expect-error: "totl" is not a key of Order }}
          <g.Column @id="typo" @label="Typo" @field="totl" />
          <g.Column @id="total" @label="Total">
            <:cell as |c|>{{c.data.customer}}</:cell>
          </g.Column>
        </LatticeGrid>
      </template>,
    )
    assert.strictEqual(cellText(3, 'sum'), '10')
    assert.strictEqual(cellText(3, 'typo'), '', 'a field that is not in the row gives no text')
    assert.strictEqual(cellText(3, 'total'), 'Customer 1', 'c.data is an Order')
    await a11yAuditChecked()
  })
})
