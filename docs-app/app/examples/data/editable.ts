// The orders of the editing examples, and their save. An edit makes a new list, as an app does
// after a save. The grid shows the new list.
import { tracked } from '@glimmer/tracking'
import type { GridRow } from '@ember-lattice/ember'
import { makeOrders } from './orders.ts'
import type { Order } from './orders.ts'

/** The row ID of an order. The edits find their row by this ID. */
export const orderId = (order: Order) => String(order.id)

/** Makes a number from the text of a key or a paste. */
export const toNumber = (text: string) => Number(text)

export class EditableOrders {
  @tracked rows: Order[]

  constructor(count = 20) {
    this.rows = makeOrders(count)
  }

  /** Save one value: here, a new list. In an app, a request to the server. */
  onCellEdit = (row: GridRow, columnId: string, value: unknown) => {
    this.rows = this.rows.map(order =>
      orderId(order) === row.id ? { ...order, [columnId]: value } : order,
    )
    return Promise.resolve()
  }
}
