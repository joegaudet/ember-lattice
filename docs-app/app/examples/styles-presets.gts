import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { ToggleGroup } from '@ember-joinery/ember'
import {
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import { LatticeGrid } from '@ember-lattice/ember'
import { makeOrders, money } from './data/orders.ts'

type Density = 'compact' | 'normal' | 'comfortable'

export default class StylesPresets extends Component {
  @tracked density: Density = 'normal'
  @tracked borders = 'rows'
  @tracked zebra = false

  table = constructTable({
    features: tableFeatures({
      coreReactivityFeature: emberReactivityBindings(),
      columnSizingFeature,
    }),
    data: makeOrders(),
    getRowId: order => String(order.id),
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80 },
      { id: 'customer', accessorKey: 'customer', header: 'Customer', size: 180 },
      { id: 'region', accessorKey: 'region', header: 'Region', size: 110 },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 110,
        meta: { lattice: { format: money, align: 'end' } },
      },
    ],
  })

  pickDensity = (value: string) => {
    if (value) this.density = value as Density
  }
  pickBorders = (value: string) => {
    if (value) this.borders = value
  }
  toggleZebra = (event: Event) => (this.zebra = (event.target as HTMLInputElement).checked)

  <template>
    <div class='demo'>
      <div class='demo-controls'>
        <ToggleGroup
          @type='single'
          @variant='outline'
          @size='sm'
          @value={{this.density}}
          @onValueChange={{this.pickDensity}}
          aria-label='Density'
          as |g|
        >
          <g.Item @value='compact'>Compact</g.Item>
          <g.Item @value='normal'>Normal</g.Item>
          <g.Item @value='comfortable'>Comfortable</g.Item>
        </ToggleGroup>
        <ToggleGroup
          @type='single'
          @variant='outline'
          @size='sm'
          @value={{this.borders}}
          @onValueChange={{this.pickBorders}}
          aria-label='Borders'
          as |g|
        >
          <g.Item @value='none'>No lines</g.Item>
          <g.Item @value='rows'>Rows</g.Item>
          <g.Item @value='cells'>Cells</g.Item>
        </ToggleGroup>
        <label><input type='checkbox' data-test-zebra {{on 'change' this.toggleZebra}} />
          Zebra</label>
      </div>
      <div class='demo-frame'>
        {{! The presets are data attributes on .lt-grid. The density also sets the row height. }}
        <LatticeGrid
          @table={{this.table}}
          @label='Orders'
          @density={{this.density}}
          data-lt-borders={{this.borders}}
          data-lt-zebra={{if this.zebra ''}}
        />
      </div>
    </div>
  </template>
}
