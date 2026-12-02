import Component from '@glimmer/component'
import type Owner from '@ember/owner'
import { htmlSafe } from '@ember/template'
import { waitForPromise } from '@ember/test-waiters'
import { modifier } from 'ember-modifier'
import {
  columnSizingFeature,
  constructTable,
  createSortedRowModel,
  emberReactivityBindings,
  rowSortingFeature,
  sortFn_basic,
  tableFeatures,
} from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { LatticeGrid as Grid } from '@ember-lattice/ember'
import type { LatticeDefinitions } from './catalog.ts'
import type { SignatureOf } from './types.ts'

type Signature = SignatureOf<LatticeDefinitions['LatticeGrid']>
type Props = Signature['Args']['props']
type Row = Props['rows'][number]
type ColumnSpec = Props['columns'][number]

const features = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  rowSortingFeature,
  sortedRowModel: createSortedRowModel(),
  sortFns: { basic: sortFn_basic },
})

const valueOf = (row: Row, key: string) => (Object.hasOwn(row, key) ? row[key] : null)

const columnDefs = (columns: ColumnSpec[]) =>
  columns.map((column): ColumnDef<typeof features, Row> => ({
    id: column.key,
    header: column.label,
    accessorFn: row => valueOf(row, column.key),
    size: column.width ?? 150,
    enableSorting: column.sortable ?? false,
    sortFn: 'basic',
    meta: { lattice: { align: column.align ?? 'start' } },
  }))

const rowIdBy = (rowKey: string | undefined) => (row: Row, index: number) =>
  rowKey === undefined ? String(index) : String(valueOf(row, rowKey) ?? index)

/** The registry component of `LatticeGrid`: one Lattice table, fed the columns and rows of the spec. */
export default class LatticeGrid extends Component<Signature> {
  table

  constructor(owner: Owner, args: Signature['Args']) {
    super(owner, args)
    const { columns, rows, rowKey } = args.props
    this.table = constructTable({
      features,
      data: rows,
      columns: columnDefs(columns),
      getRowId: rowIdBy(rowKey),
    })
  }

  private last: [ColumnSpec[], Row[], string | undefined] = [
    this.args.props.columns,
    this.args.props.rows,
    this.args.props.rowKey,
  ]

  /**
   * Gives the table the new rows and columns, so the sort stays while a model streams. It runs
   * in a microtask after the render: the grid read the table options in this render.
   */
  sync = modifier(
    (_el: HTMLElement, [columns, rows, rowKey]: [ColumnSpec[], Row[], string | undefined]) => {
      const [lastColumns, lastRows, lastKey] = this.last
      if (columns === lastColumns && rows === lastRows && rowKey === lastKey) return
      this.last = [columns, rows, rowKey]
      void waitForPromise(
        Promise.resolve().then(() => {
          if (this.isDestroying) return
          this.table.setOptions(old => ({
            ...old,
            data: rows,
            columns: columns === lastColumns ? old.columns : columnDefs(columns),
            getRowId: rowIdBy(rowKey),
          }))
        }),
      )
    },
  )

  get style() {
    return htmlSafe(`block-size: ${this.args.props.height ?? 400}px`)
  }

  <template>
    <div style={{this.style}} {{this.sync @props.columns @props.rows @props.rowKey}} ...attributes>
      <Grid @table={{this.table}} @label={{@props.label}} @density={{@props.density}} />
    </div>
  </template>
}
