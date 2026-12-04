# Row Models

A row model gives the grid its rows. Without `@rowModel`, the grid shows the rows of the table
(the client row model). With `@rowModel`, it shows the rows of a model from
`@ember-lattice/data`. Rows that are not loaded show as skeleton rows.

| Model              | Use it for                                                              |
| ------------------ | ----------------------------------------------------------------------- |
| client (the table) | Small and medium sets. All rows in memory. The table sorts and filters. |
| `loadAllRows`      | Load all rows from a source one time, then give them to the table.      |
| `InfiniteRowModel` | Big flat sets. Offset blocks, an LRU block cache, abort on fast scroll. |
| `CursorRowModel`   | Lists and deep scroll. Keyset blocks in two directions from an anchor.  |
| `ServerRowModel`   | Server groups, aggregates and pivot. Group rows open lazily.            |
| `ViewportRowModel` | Live data at a high rate. Only the rows in view, with pushed changes.   |

## Manual mode

With a server row model, the server sorts, filters and groups. Put the table in manual mode:

```ts
const table = constructTable({
  features,
  columns,
  data: [],
  manualSorting: true,
  manualFiltering: true,
  manualGrouping: true,
})
```

The row model reads the sort, filter and group state of the table, and puts it in each request.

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

Call `disconnect()` on a viewport model to stop its live updates.

## Load a range

`loadRange(start, end)` loads the rows from `start` to `end` (exclusive). The promise resolves
when each row is loaded or failed. The blocks of the range stay, also above `maxBlocks`, until
the next call. The grid calls it after it refuses a copy of rows that are not loaded, so the
next copy succeeds. A row model of your own can also have `loadRange`.

## Refresh and transactions

Each model has `refresh({ purge })`, `retryFailed()`, `applyTransaction(tx)` and
`applyTransactionAsync(tx)`. The async form applies all the transactions of one frame in one
update. A transaction has `add`, `update` and `remove`. On the server model, a transaction has a
`route`: the group path of its rows.

## Block states

A Switchyard machine runs each block: `idle`, `loading`, `loaded`, `stale`, `reloading` and
`failed`. Only the load path uses the machine. Scroll and render read tracked fields, never the
machine.
