# Every Collection

One data set of 24 orders shows as a table, a list, a board and a sheet. Use the switch to
change the view. All four views show the same rows, so an edit in one view shows in the others.

Try these steps:

1. On the board, move an order to a different lane.
2. Pick the sheet. The sheet loads IronCalc in a worker the first time. The last row has a
   `SUM` formula.
3. In the sheet, change a total. Then pick the table: the order has the new total.

These demos run fully in your browser. There is no hosted server (ADR 0025).

<Example @name="demos-every-collection" @title="One data set, four views" @fullWidth={{true}} />

## How it works

The table, the list and the board read the same tracked array. A board move is an edit: the app
makes a new array. The grid gets it as `@data`, and shows the new rows.

```ts
move = (order: Order, toLane: Status) => {
  this.orders = this.orders.map(o => (o.id === order.id ? { ...o, status: toLane } : o))
}
```

The sheet is a `Workbook` with IronCalc in a worker. The app makes a sheet doc from the orders,
with one row ID for each order. A reference in a formula is `{{column,row}}` by ID, so the
`SUM` stays correct when rows move.

```ts
{ row: 'sum', col: 'total', formula: `=SUM({{total,${rows[0]}:total,${rows.at(-1)}}})` }
```

When you leave the sheet, the app reads the cells back into the orders. Open the Template tab
of the demo for the full source, and the Test tab for its test.
