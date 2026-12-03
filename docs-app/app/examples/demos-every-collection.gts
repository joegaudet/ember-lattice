import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { Badge, Card, Item, Spinner, ToggleGroup } from '@ember-joinery/ember'
import {
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeBoard, LatticeGrid, LatticeList } from '@ember-lattice/ember'
import { Workbook } from '@ember-lattice/sheet'
import type { WorkbookDoc } from '@ember-lattice/sheet'
import { LatticeSheet, sheetCellEdit } from '@ember-lattice/sheet/surface'
import { EditController } from '@ember-lattice/editing'
import { createWorkerEngine } from '@ember-lattice/formula-ironcalc'
import { makeOrders, money, STATUS_LABELS, STATUSES } from './data/orders.ts'
import type { Order, Status } from './data/orders.ts'

type View = 'table' | 'list' | 'board' | 'sheet'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
})

const idOf = (order: Order) => String(order.id)
const statusOf = (order: Order) => order.status
const statusLabel = (status: Status) => STATUS_LABELS[status]
const isView = (view: View, value: View) => view === value
const statusByLabel = new Map(STATUSES.map(s => [STATUS_LABELS[s].toLowerCase(), s]))

/** The orders as a sheet: one row for each order, and a SUM formula under the totals. */
function sheetOf(orders: Order[]): WorkbookDoc {
  const rows = orders.map(o => `o${o.id}`)
  return {
    styles: { head: { bold: true } },
    sheets: [
      {
        id: 'orders',
        name: 'Orders',
        rows: ['head', ...rows, 'sum'],
        cols: ['id', 'customer', 'status', 'total'],
        frozen: { rows: 1, cols: 0 },
        cells: [
          { row: 'head', col: 'id', value: 'Order', style: 'head' },
          { row: 'head', col: 'customer', value: 'Customer', style: 'head' },
          { row: 'head', col: 'status', value: 'Status', style: 'head' },
          { row: 'head', col: 'total', value: 'Total', style: 'head' },
          ...orders.flatMap(o => [
            { row: `o${o.id}`, col: 'id', value: o.id },
            { row: `o${o.id}`, col: 'customer', value: o.customer },
            { row: `o${o.id}`, col: 'status', value: STATUS_LABELS[o.status] },
            { row: `o${o.id}`, col: 'total', value: o.total, format: '$#,##0' },
          ]),
          { row: 'sum', col: 'status', value: 'Sum', style: 'head' },
          {
            row: 'sum',
            col: 'total',
            formula: `=SUM({{total,${rows[0]}:total,${rows.at(-1)}}})`,
            format: '$#,##0',
          },
        ],
      },
    ],
  }
}

/** One data set. The table, the list, the board and the sheet all show `this.orders`. */
export default class EveryCollection extends Component {
  @tracked view: View = 'table'
  @tracked orders = makeOrders(24)
  /** The workbook, once IronCalc loaded it. */
  @tracked sheetBook: Workbook | undefined

  table = constructTable({
    features,
    data: this.orders,
    getRowId: idOf,
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80 },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
      {
        id: 'status',
        accessorKey: 'status',
        header: 'Status',
        size: 110,
        meta: { lattice: { format: (value: unknown) => STATUS_LABELS[value as Status] } },
      },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 100,
        meta: { lattice: { format: money, align: 'end' } },
      },
    ],
  })

  // The sheet loads IronCalc in a worker the first time that you pick it.
  engineWorker: Worker | undefined
  book: Workbook | undefined
  editing = new EditController({ onCellEdit: sheetCellEdit })

  constructor(owner: unknown, args: object) {
    super(owner as never, args as never)
    registerDestructor(this, () => this.engineWorker?.terminate())
  }

  pick = (value: string) => {
    if (!value || value === this.view) return
    if (this.view === 'sheet') this.readSheet()
    this.view = value as View
    if (value === 'sheet') void this.loadSheet()
  }

  setOrders(orders: Order[]) {
    this.orders = orders
    this.table.setOptions(old => ({ ...old, data: orders }))
  }

  /** A board move is an edit: the app changes the data, and every view follows. */
  move = (order: Order, toLane: Status) => {
    this.setOrders(this.orders.map(o => (o.id === order.id ? { ...o, status: toLane } : o)))
  }

  async loadSheet() {
    this.sheetBook = undefined
    this.engineWorker ??= new Worker(new URL('../../workers/ironcalc.worker.ts', import.meta.url), {
      type: 'module',
    })
    this.book ??= new Workbook(createWorkerEngine(this.engineWorker))
    await this.book.load(sheetOf(this.orders))
    if (!this.isDestroying && this.view === 'sheet') this.sheetBook = this.book
  }

  /** The sheet edits go back to the data: the customer, a known status and a number total. */
  readSheet() {
    const sheet = this.sheetBook?.sheets[0]
    if (!sheet) return
    this.setOrders(
      this.orders.map(o => {
        const value = (col: string) => sheet.cell(`o${o.id}`, col)?.value
        const customer = value('customer')
        const status = statusByLabel.get(String(value('status')).toLowerCase())
        const total = value('total')
        return {
          ...o,
          customer: typeof customer === 'string' ? customer : o.customer,
          status: status ?? o.status,
          total: typeof total === 'number' ? total : o.total,
        }
      }),
    )
  }

  get counts() {
    return STATUSES.map(status => ({
      label: STATUS_LABELS[status],
      count: this.orders.filter(o => o.status === status).length,
    }))
  }

  get sum() {
    return money(this.orders.reduce((sum, o) => sum + o.total, 0))
  }

  <template>
    <Card class='demo-shell' as |c|>
      <c.Header>
        <c.Title>Orders</c.Title>
        <c.Description>24 orders. One data set, four views.</c.Description>
        <c.Action>
          <ToggleGroup
            @type='single'
            @variant='outline'
            @size='sm'
            @value={{this.view}}
            @onValueChange={{this.pick}}
            aria-label='View'
            as |g|
          >
            <g.Item @value='table'>Table</g.Item>
            <g.Item @value='list'>List</g.Item>
            <g.Item @value='board'>Board</g.Item>
            <g.Item @value='sheet'>Sheet</g.Item>
          </ToggleGroup>
        </c.Action>
      </c.Header>
      <c.Content>
        <div class='demo-frame demo-frame-tall demo-board'>
          {{#if (isView this.view 'table')}}
            <LatticeGrid @table={{this.table}} @label='Orders' />
          {{else if (isView this.view 'list')}}
            <LatticeList
              @items={{this.orders}}
              @label='Orders'
              @getItemId={{idOf}}
              @estimateSize={{64}}
              as |order|
            >
              <Item @variant='outline' @size='sm' class='demo-post' as |i|>
                <i.Content>
                  <i.Title><a href='#order-{{order.id}}'>Order
                      {{order.id}}:
                      {{order.customer}}</a></i.Title>
                  <i.Description>{{money order.total}}</i.Description>
                </i.Content>
                <i.Actions><Badge @variant='secondary'>{{statusLabel
                      order.status
                    }}</Badge></i.Actions>
              </Item>
            </LatticeList>
          {{else if (isView this.view 'board')}}
            <LatticeBoard
              @items={{this.orders}}
              @label='Orders by status'
              @getItemId={{idOf}}
              @lanes={{STATUSES}}
              @laneOf={{statusOf}}
              @laneLabel={{statusLabel}}
              @onMove={{this.move}}
              @estimateSize={{56}}
              as |order|
            >
              <Item @variant='outline' @size='sm' class='demo-tile' as |i|>
                <i.Content>
                  <i.Title>Order {{order.id}}</i.Title>
                  <i.Description>{{order.customer}}</i.Description>
                </i.Content>
              </Item>
            </LatticeBoard>
          {{else if this.sheetBook}}
            <LatticeSheet @workbook={{this.sheetBook}} @label='Orders' @editing={{this.editing}} />
          {{else}}
            <div class='demo-loading'><Spinner @label='Loading the formula engine' />
              Loading the formula engine…</div>
          {{/if}}
        </div>
      </c.Content>
      <c.Footer class='demo-meta'>
        {{#each this.counts as |s|}}
          <Badge @variant='outline'>{{s.label}}: {{s.count}}</Badge>
        {{/each}}
        <Badge>Sum {{this.sum}}</Badge>
      </c.Footer>
    </Card>
  </template>
}
