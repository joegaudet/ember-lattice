// The Grid demo: 100k rows and 50 columns, with selection, pinned columns, a column group and
// full cell components. The maintainer wires the route.
import Component from '@glimmer/component'
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'
import type { LatticeCellSignature } from '@ember-lattice/ember'
import GridStyles from './grid-styles.gts'
import { makeTable } from './fixtures.ts'
import type { TableSpec } from './fixtures.ts'

/** A full cell: a component that shows its value in a badge. */
export class BadgeCell extends Component<LatticeCellSignature> {
  get text() {
    const value = this.args.value
    return typeof value === 'string' || typeof value === 'number' ? value : ''
  }
  <template>
    <span class="demo-badge">{{this.text}}</span>
  </template>
}

export const DEMO_SPEC: TableSpec = {
  rowCount: 100_000,
  colCount: 50,
  before: [selectionColumn()],
  pinning: { start: ['__lattice_select', 'c0'], end: ['c49'] },
  groups: [{ header: 'Order', size: 3 }],
  lattice: {
    0: { align: 'end' },
    2: { cell: BadgeCell },
    3: { cell: BadgeCell },
  },
}

export default class DemoGrid extends Component {
  table = makeTable(DEMO_SPEC)

  <template>
    <GridStyles />
    <LatticeGrid @table={{this.table}} @label="Orders" @rowHeight={{32}} />
  </template>
}
