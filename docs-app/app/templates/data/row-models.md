# Row Models

A row model gives the grid its rows. Without `@rowModel`, the grid shows the rows of `@data` (the
client row model). With `@rowModel`, it shows the rows of a model from
`@ember-lattice/data`. Rows that are not loaded show as skeleton rows.

| Model              | Use it for                                                              |
| ------------------ | ----------------------------------------------------------------------- |
| client (the table) | Small and medium sets. All rows in memory. The table sorts and filters. |
| `loadAllRows`      | Load all rows from a source one time, then give them to the table.      |
| `InfiniteRowModel` | Big flat sets. Offset blocks, an LRU block cache, abort on fast scroll. |
| `CursorRowModel`   | Lists and deep scroll. Keyset blocks in two directions from an anchor.  |
| `ServerRowModel`   | Server groups, aggregates and pivot. Group rows open lazily.            |
| `ViewportRowModel` | Live data at a high rate. Only the rows in view, with pushed changes.   |

## Give a model to the grid

The grid makes its table, so the row model must get that table. Each model has `forGrid`. It
takes the options of the model with no `table`, and gives a function. Give the function as
`@rowModel`. The grid calls it with its table:

```ts
import { InfiniteRowModel } from '@ember-lattice/data'

const rows = InfiniteRowModel.forGrid({ source, blockSize: 100 })
```

```hbs
<LatticeGrid @rowModel={{rows}} @label='Orders' as |g|>
  <g.Column @id='customer' @label='Customer' @sortable={{true}} />
</LatticeGrid>
```

With a `@rowModel`, `@data` is optional. The grid owns a model that it makes from the function.
It calls `disconnect()` on that model when the grid goes, or when a new function replaces it. A
model that you give as an object is yours: call `disconnect()` on it when your component goes.

## Manual mode

With a server row model, the server sorts, filters and groups. With a `@rowModel`, the grid puts
its table in manual mode: `manualSorting`, `manualFiltering`, `manualGrouping` and
`manualPagination`. The row model reads the sort, filter and group state of the table, and puts
it in each request. Give the features of the query in `@features`, for example
`columnGroupingFeature`.

## Infinite

The infinite model loads blocks of `blockSize` rows when they come into view. It keeps at most
`maxBlocks` blocks, and drops the oldest one. A fast scroll aborts the requests of blocks that
left the view. The example shows each request:

<Example @name="data-infinite" @title="10,000 rows in blocks of 100" @fullWidth={{true}} />

## Server

The server model loads the group rows of a level first. A group row loads its own rows when it
opens. Each group has its own block cache. Read [Rows](/features/rows.md) for an example. The
server model also has the grand total. The Grid shows the pivot result columns of a pivot
request.

## Viewport

The viewport model tells the source which rows are in view. The source sends those rows, and
pushes their changes. Click the button to push a change, as a server does:

<Example @name="data-viewport" @title="Pushed changes" @fullWidth={{true}} />

The grid changes the row in place. ADR 0010 has the measured result. In the test browser, the
viewport model applied 2,000 updates in two seconds (1,000 a second). There were 0 dropped frames
out of 121.

`disconnect()` stops the live updates of a viewport model.

## Refresh and transactions

Each model has `refresh({ purge })`, `retryFailed()`, `applyTransaction(tx)` and
`applyTransactionAsync(tx)`. The async form applies all the transactions of one frame in one
update. A transaction has `add`, `update` and `remove`. On the server model, a transaction has a
`route`: the group path of its rows.

## Block states

A Switchyard machine runs each block: `idle`, `loading`, `loaded`, `stale`, `reloading` and
`failed`. Only the load path uses the machine. Scroll and render read tracked fields, never the
machine.
