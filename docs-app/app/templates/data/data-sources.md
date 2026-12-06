# Data Sources

A row model reads its rows from a `DataSource`:

```ts
interface DataSource<Row> {
  capabilities: DataSourceCapabilities
  getRows(request: RowsRequest, signal: AbortSignal): Promise<RowsResponse<Row>>
  subscribe?(onChange: (tx: Transaction<Row>) => void): () => void
  mutate?(ops: RowOp<Row>[]): Promise<MutateResult<Row>>
  getRowId(row: Row): string
}
```

`capabilities` tells the row model what the server does: `sort`, `filter`, `group`,
`aggregate`, `pivot`, `tree`, `count`, `transactions` and `push`.

## fetch

`fetchDataSource` sends the Lattice protocol over `fetch`. `POST` sends the request as the JSON
body. `GET` sends it as JSON in the `q` query param.

In the example, a function in the page acts as the server. It checks the request against the
allow-list and answers it. Sort a column to see the new request:

<Example @name="data-fetch" @title="fetch and the wire protocol" @fullWidth={{true}} />

```ts
import { fetchDataSource } from '@ember-lattice/data-fetch'

const source = fetchDataSource({
  url: '/orders/rows',
  headers: { authorization: `Bearer ${token}` },
  getRowId: row => String(row.id),
})
```

An HTTP error, or a body with no `rows` array, rejects with `FetchDataSourceError`. The row
model marks the block failed. `retryFailed()` loads the block again.

## Rows in memory

`arrayDataSource(rows, allowList)` answers each request with the reference evaluator of the
protocol. Thus it gives the same answers as a server that passes the conformance suite. Its
`push(tx)` sends a transaction to the subscribers. Use it for tests, demos and small sets. Most
examples in this guide use it.

## WarpDrive

`@ember-lattice/data-warp-drive` sends each request through `store.request` or a
`RequestManager`. `links.next` and `links.prev` of a JSON:API response are the cursors, and
`meta.total` is the count. The records stay in the WarpDrive cache.

```ts
import { warpDriveDataSource } from '@ember-lattice/data-warp-drive'

const source = warpDriveDataSource({
  store,
  buildRequest: request => ({
    url: `/api/orders?sort=${request.sort.map(s => (s.dir === 'desc' ? '-' : '') + s.column)}`,
    method: 'GET',
  }),
})
```

The adapter has no `mutate`. Save a record with your store. Default capabilities: sort, filter
and count.

A FastAPI host can serve these documents through
[millwork-fastapi](https://github.com/joegaudet/millwork/tree/main/python/millwork-fastapi). It
reads `sort=-col`, `filter[col]`, `page[number]` and `page[size]`, and it sends the links and
`meta.total`. Ask for `page[number]=1` in `buildRequest`. The
[lattice-grid README](https://github.com/joegaudet/ember-lattice/tree/main/python/lattice-grid#jsonapi-for-warpdrive)
shows the route and the matching `buildRequest`.

## GraphQL

`@ember-lattice/data-graphql` reads Relay connections, for the cursor row model. GraphQL has no
standard for sort and filter, so map them in `variables`:

```ts
import { relayDataSource } from '@ember-lattice/data-graphql'

const source = relayDataSource({
  url: '/graphql',
  query: ORDERS_QUERY, // with $first, $after, $last and $before
  variables: request => ({ order: request.sort[0]?.column }),
  select: data => data.orders,
  getRowId: node => node.id,
  capabilities: { sort: true },
})
```

The adapter rejects an offset range. Use it with `CursorRowModel`.

## AG Grid servers

`@ember-lattice/data-ag-grid` wraps a server that uses the AG Grid server-side row model
protocol. Use it to move an AG Grid app to Lattice and keep the server as it is. Read
[Migrate from AG Grid](/migrate/ag-grid.md).

```ts
import { agGridDataSource } from '@ember-lattice/data-ag-grid'

const source = agGridDataSource({ url: '/ssrm', getRowId: row => String(row.id) })
```
