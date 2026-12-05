import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { Badge, Card, Label, Spinner, Switch } from '@ember-joinery/ember'
import { columnGroupingFeature, rowExpandingFeature } from '@ember-lattice/core'
import { ServerRowModel } from '@ember-lattice/data'
import type { TOC } from '@ember/component/template-only'
import { LatticeGrid } from '@ember-lattice/ember'
import type { GridColumns } from '@ember-lattice/ember'
import type { Transaction } from '@ember-lattice/protocol'
import {
  TRADE_AGGREGATE,
  TRADE_ALLOW_LIST,
  TRADE_GROUP_BY,
  TRADE_PIVOT,
  type Trade,
} from './demos/datasets.ts'
import { workerSource } from './demos/worker-source.ts'

// The server groups, sorts and sums the rows. The grouping is table state.
const features = { columnGroupingFeature, rowExpandingFeature }
const initialState = { grouping: [...TRADE_GROUP_BY] }

const count = new Intl.NumberFormat('en-US')
const price = new Intl.NumberFormat('en-US', { minimumFractionDigits: 2, maximumFractionDigits: 2 })
const number = (value: unknown) => (value == null ? '' : count.format(Number(value)))
const money = (value: unknown) => (value == null ? '' : price.format(Number(value)))
const signed = (value: unknown) =>
  value == null ? '' : `${Number(value) > 0 ? '+' : ''}${price.format(Number(value))}`

/** The columns of both grids. A component can render the declarations that a grid yields. */
const TradeColumns: TOC<{ Args: { g: GridColumns<Trade> } }> = <template>
  <@g.Column @id='region' @label='Region' @size={{180}} @sortable={{true}} />
  <@g.Column @id='desk' @label='Desk' @size={{100}} @sortable={{true}} />
  <@g.Column @id='symbol' @label='Symbol' @size={{100}} @sortable={{true}} />
  <@g.Column @id='side' @label='Side' @size={{80}} @sortable={{true}} />
  <@g.Column
    @id='qty'
    @label='Quantity'
    @size={{130}}
    @sortable={{true}}
    @format={{number}}
    @align='end'
  />
  <@g.Column
    @id='price'
    @label='Price'
    @size={{100}}
    @sortable={{true}}
    @format={{money}}
    @align='end'
  />
  <@g.Column
    @id='change'
    @label='Change'
    @size={{100}}
    @sortable={{true}}
    @format={{signed}}
    @align='end'
  />
</template>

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
  makeRows = ServerRowModel.forGrid({
    source: this.source,
    blockSize: 100,
    aggregate: TRADE_AGGREGATE,
  })
  makePivotRows = ServerRowModel.forGrid({
    source: this.source,
    blockSize: 100,
    aggregate: TRADE_AGGREGATE,
    pivot: TRADE_PIVOT,
  })

  /** The row model of the grid in view. The grid makes it from its table. */
  model: { applyTransactionAsync(tx: Transaction<Trade>): Promise<void> } | undefined
  rows = (table: object) => (this.model = this.makeRows(table))
  pivotRows = (table: object) => (this.model = this.makePivotRows(table))

  constructor(owner: unknown, args: Signature['Args']) {
    super(owner as never, args)
    // A pushed change goes to the rows of its group, with the other changes of the frame.
    const stop = this.source.subscribe!(tx => {
      this.updates += tx.update?.length ?? 0
      void this.model?.applyTransactionAsync(tx)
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
            {{! The server adds a column for each pivot key, after the declared columns. }}
            <LatticeGrid
              @rowModel={{this.pivotRows}}
              @features={{features}}
              @initialState={{initialState}}
              @label='Trades by side'
              as |g|
            >
              <TradeColumns @g={{g}} />
            </LatticeGrid>
          {{else}}
            <LatticeGrid
              @rowModel={{this.rows}}
              @features={{features}}
              @initialState={{initialState}}
              @label='Trades'
              as |g|
            >
              <TradeColumns @g={{g}} />
            </LatticeGrid>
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
