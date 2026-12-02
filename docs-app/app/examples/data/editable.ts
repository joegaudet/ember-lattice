// An editable table of orders, for the editing examples. An edit makes a new list and gives it
// to the table, as an app does after a save.
import {
  cellSelectionFeature,
  columnSizingFeature,
  constructTable,
  emberReactivityBindings,
  tableFeatures,
} from '@ember-lattice/core'
import type { GridRow } from '@ember-lattice/ember'
import '@ember-lattice/editing'
import { makeOrders, money, STATUSES, statusText } from './orders.ts'
import type { Order } from './orders.ts'

export const editFeatures = tableFeatures({
  coreReactivityFeature: emberReactivityBindings(),
  columnSizingFeature,
  // Ranges, the clipboard and the fill handle need cell selection.
  cellSelectionFeature,
})

export function makeEditableOrders(count = 20) {
  let data = makeOrders(count)
  const table = constructTable({
    features: editFeatures,
    data,
    getRowId: (order: Order) => String(order.id),
    autoResetCellSelection: false,
    columns: [
      { id: 'id', accessorKey: 'id', header: 'Order', size: 80 },
      {
        id: 'customer',
        accessorKey: 'customer',
        header: 'Customer',
        size: 180,
        meta: { lattice: { editor: 'input' } },
      },
      {
        id: 'status',
        accessorKey: 'status',
        header: 'Status',
        size: 120,
        meta: { lattice: { editor: 'select', options: STATUSES, format: statusText } },
      },
      {
        id: 'total',
        accessorKey: 'total',
        header: 'Total',
        size: 110,
        meta: {
          lattice: {
            editor: 'number',
            parse: (text: string) => Number(text),
            format: money,
            align: 'end',
          },
        },
      },
    ],
  })
  /** Save one value: here, a new list for the table. In an app, a request to the server. */
  const onCellEdit = (row: GridRow, columnId: string, value: unknown) => {
    data = data.map(order =>
      String(order.id) === row.id ? { ...order, [columnId]: value } : order,
    )
    table.setOptions(old => ({ ...old, data }))
    return Promise.resolve()
  }
  return { table, onCellEdit }
}
