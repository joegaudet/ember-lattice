import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { Badge, Card, Label, Spinner, Switch } from '@ember-joinery/ember'
import {
  columnGroupingFeature,
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  rowExpandingFeature,
  rowSortingFeature,
  tableFeatures,
} from '@ember-lattice/core'
import { ServerRowModel } from '@ember-lattice/data'
import { LatticeGrid } from '@ember-lattice/ember'
import {
  TRADE_AGGREGATE,
  TRADE_ALLOW_LIST,
  TRADE_GROUP_BY,
  TRADE_PIVOT,
  type Trade,
} from './demos/datasets.ts'
import { workerSource } from './demos/worker-source.ts'

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnGroupingFeature,
  columnSizingFeature,
  rowExpandingFeature,
  rowSortingFeature,
})

const count = new Intl.NumberFormat('en-US')
const price = new Intl.NumberFormat('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const number = (value: unknown) => (value == null ? '' : count.format(Number(value)))
const money = (value: unknown) => (value == null ? '' : price.format(Number(value)))
const signed = (value: unknown) =>
  value == null ? '' : `${Number(value) > 0 ? '+' : ''}${price.format(Number(value))}`

// Manual mode: the server groups, sorts and sums, not the table.
const makeTable = () =>
  constructTable({
    features,
    data: [] as Trade[],
    manualGrouping: true,
    manualSorting: true,
    initialState: { grouping: [...TRADE_GROUP_BY] },
    columns: [
      { id: 'region', accessorKey: 'region', header: 'Region', size: 180 },
      { id: 'desk', accessorKey: 'desk', header: 'Desk', size: 100 },
      { id: 'symbol', accessorKey: 'symbol', header: 'Symbol', size: 100 },
      { id: 'side', accessorKey: 'side', header: 'Side', size: 80 },
      {
        id: 'qty',
        accessorKey: 'qty',
        header: 'Quantity',
        size: 130,
        meta: { lattice: { format: number, align: 'end' } },
      },
      {
        id: 'price',
        accessorKey: 'price',
        header: 'Price',
        size: 100,
        meta: { lattice: { format: money, align: 'end' } },
      },
      {
        id: 'change',
        accessorKey: 'change',
        header: 'Change',
        size: 100,
        meta: { lattice: { format: signed, align: 'end' } },
      },
    ],
  })

interface Signature {
  Args: {
    /** The rows that the worker makes. Default 1,000,000. */
    rows?: number
  }
}

/** One million trades in a worker. The grid asks for each group level and each block. */
export default class MillionRows extends Component<Signature> {
  @tracked pivot = false
  @tracked live = true
  @tracked updates = 0
  @tracked rowCount: number | undefined
  @tracked readyMs = 0

  source = workerSource<Trade>('trades', this.args.rows ?? 1_000_000, TRADE_ALLOW_LIST)
  table = makeTable()
  rows = new ServerRowModel({
    source: this.source,
    table: this.table,
    blockSize: 100,
    aggregate: TRADE_AGGREGATE,
  })
  pivotTable = makeTable()
  pivotRows = new ServerRowModel({
    source: this.source,
    table: this.pivotTable,
    blockSize: 100,
    aggregate: TRADE_AGGREGATE,
    pivot: TRADE_PIVOT,
  })

  constructor(owner: unknown, args: Signature['Args']) {
    super(owner as never, args)
    // A pushed change goes to the rows of its group, with the other changes of the frame.
    const stop = this.source.subscribe!(tx => {
      this.updates += tx.update?.length ?? 0
      void this.rows.applyTransactionAsync(tx)
      void this.pivotRows.applyTransactionAsync(tx)
    })
    void this.source.ready.then(ready => {
      if (this.isDestroying) return
      this.rowCount = ready.count
      this.readyMs = Math.round(ready.ms)
      this.source.ticks(this.live)
    })
    registerDestructor(this, () => {
      stop()
      this.source.terminate()
    })
  }

  get rowText() {
    return this.rowCount === undefined ? '' : count.format(this.rowCount)
  }

  get updateText() {
    return count.format(this.updates)
  }

  setLive = (on: boolean) => {
    this.live = on
    this.source.ticks(on)
  }

  setPivot = (on: boolean) => (this.pivot = on)

  <template>
    <Card class='demo-shell' as |c|>
      <c.Header>
        <c.Title>Trades</c.Title>
        <c.Description>Grouped by region and desk on a server in a Web Worker.</c.Description>
        <c.Action class='demo-meta'>
          <span class='demo-switch'>
            <Switch id='million-pivot' @checked={{this.pivot}} @onCheckedChange={{this.setPivot}} />
            <Label for='million-pivot'>Pivot by side</Label>
          </span>
          <span class='demo-switch'>
            <Switch id='million-live' @checked={{this.live}} @onCheckedChange={{this.setLive}} />
            <Label for='million-live'>Live prices</Label>
          </span>
        </c.Action>
      </c.Header>
      <c.Content>
        <div class='demo-frame demo-frame-tall'>
          {{#if this.pivot}}
            <LatticeGrid
              @table={{this.pivotTable}}
              @rowModel={{this.pivotRows}}
              @label='Trades by side'
            />
          {{else}}
            <LatticeGrid @table={{this.table}} @rowModel={{this.rows}} @label='Trades' />
          {{/if}}
        </div>
      </c.Content>
      <c.Footer class='demo-meta' data-test-server>
        {{#if this.rowText}}
          <Badge>{{this.rowText}} rows in the worker</Badge>
          <Badge @variant='outline'>First level in {{this.readyMs}} ms</Badge>
        {{else}}
          <Spinner @label='The worker makes the rows' />
          <span>The worker makes the rows…</span>
        {{/if}}
        <Badge @variant='secondary' data-test-updates>{{this.updateText}} price updates</Badge>
      </c.Footer>
    </Card>
  </template>
}
