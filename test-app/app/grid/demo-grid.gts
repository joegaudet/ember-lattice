// The Grid demo: 100k rows and 50 columns, with selection, pinned columns, a column group and
// full cell components. The /grid route shows it.
import Component from '@glimmer/component'
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'
import type { LatticeCellSignature } from '@ember-lattice/ember'
import { badgeClasses } from '@ember-joinery/ember'
import { makeTable } from './fixtures.ts'
import type { TableSpec } from './fixtures.ts'

// The Joinery badge classes, made one time: a modifier for each cell costs time in the bench.
const BADGE = badgeClasses({ variant: 'secondary' })

/** A full cell: a component that shows its value in a Joinery badge. */
export class BadgeCell extends Component<LatticeCellSignature> {
  get text() {
    const value = this.args.value
    return typeof value === 'string' || typeof value === 'number' ? value : ''
  }
  <template>
    <span class="demo-badge {{BADGE}}" data-slot="badge">{{this.text}}</span>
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
    <div style="block-size: 70vh">
      <LatticeGrid @table={{this.table}} @label="Orders" @rowHeight={{32}} />
    </div>
  </template>
}
