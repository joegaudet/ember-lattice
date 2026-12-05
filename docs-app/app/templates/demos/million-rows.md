# Million Rows

A grid of 1,000,000 trades, grouped by region and desk on the server. The prices tick a few
times each second. The page never holds the million rows: it holds only the blocks in view.

Try these steps:

1. Open a region. Then open a desk. Each level loads from the server when you open it.
2. Turn on **Pivot by side**. The server puts a column under each side (Buy and Sell).
3. Turn off **Live prices** to stop the live updates.

The server runs in a Web Worker in your browser (ADR 0025). The worker makes the rows, so the
first level takes a second or two to come. The page thread stays free.

<Example @name="demos-million-rows" @title="1,000,000 rows in a worker" @fullWidth={{true}} />

## How it works

The grid uses `ServerRowModel`, the model for server groups, aggregates and pivot. It asks for
each group level and each block of rows with a Lattice protocol request.

```ts
makeRows = ServerRowModel.forGrid({
  source: this.source,
  blockSize: 100,
  aggregate: [{ column: 'qty', fn: 'sum' }],
})
// The grid calls this function with its table. The app keeps the model for the live updates.
rows = (table: object) => (this.model = this.makeRows(table))
```

The grid gets `rows` as `@rowModel`, and declares the columns in its block.

The source is `workerSource`: a `DataSource` that sends each request to the worker. To the row
model it is the same as `fetchDataSource` over HTTP. In the worker, the real protocol code
answers each request. `parseRowsRequest` checks it against the allow-list, and `evaluate` runs
it.

An excerpt of `docs-app/workers/row-server.ts`:

```ts
const parsed = parseRowsRequest(request, allowList)
if (!parsed.ok) throw new ProtocolValidationError(parsed.errors)
const req = parsed.value
// A leaf block: `evaluate` over the rows of its group. A group level comes from the cache.
return evaluate(req, scope(req), allowList)
```

`evaluate` reads every row that it gets. So the worker keeps an index on the group columns, as a
database does. It gives `evaluate` only the rows of the open group. It also keeps each group
level that it computed. The worker does not group or sum the prices, so a tick does not change a
cached level.

A live update is a transaction with the route of its group. The page gives it to the row
model, which changes the row in place:

```ts
this.source.subscribe(tx => void this.model?.applyTransactionAsync(tx))
```

## What we measured

In Node 24 on a laptop, one `evaluate` call over 1,000,000 rows took 0.6 s to 2.5 s. One flat
page took 0.6 s, and a group level with a pivot took 2.5 s. With the index, a block of one desk
(about 21,000 rows) takes a few ms. In the browser, the worker made the rows and the first level
in about 2 s. The page thread had no long task after the guide itself loaded. ADR 0025 has the
details.
