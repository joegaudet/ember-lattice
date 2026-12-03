import { evaluate, fromAgGrid, toAgGrid } from '@ember-lattice/protocol'
import { makeOrders, ORDER_ALLOW_LIST } from './data/orders.ts'

// A request as AG Grid's server-side row model sends it to your server.
const agGridRequest = {
  startRow: 0,
  endRow: 3,
  rowGroupCols: [],
  valueCols: [],
  pivotCols: [],
  pivotMode: false,
  groupKeys: [],
  sortModel: [{ colId: 'total', sort: 'desc' as const }],
  filterModel: {
    region: { filterType: 'set', values: ['North', 'South'] },
    total: { filterType: 'number', type: 'greaterThan', filter: 300 },
  },
}

// The same request in the Lattice protocol. A server still checks it with parseRowsRequest.
const request = fromAgGrid(agGridRequest, { columns: ORDER_ALLOW_LIST })
// The answer, back in AG Grid's shape, for `params.success()`.
const reply = toAgGrid(evaluate(request, makeOrders(), ORDER_ALLOW_LIST))

const json = (value: unknown) => JSON.stringify(value, null, 2)

<template>
  <div class='demo'>
    <p>The Lattice request:</p>
    <pre class='demo-output' tabindex='0' data-test-request>{{json request}}</pre>
    <p>The AG Grid reply:</p>
    <pre class='demo-output' tabindex='0' data-test-reply>{{json reply}}</pre>
  </div>
</template>
