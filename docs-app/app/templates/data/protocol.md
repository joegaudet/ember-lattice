# The Protocol

The Lattice wire protocol, version 1, is one request and one response for every row model and
every server. `@ember-lattice/protocol` has the types and a JSON Schema for each message. It
also has the request parser, a reference evaluator and a conformance suite. It is plain
TypeScript, with no Ember and no runtime dependencies. ADR 0005 has every rule.

## The request

```ts
interface RowsRequest {
  v: 1
  range: { start: number; end: number } | { after?: string; before?: string; limit: number }
  sort: { column: string; dir: 'asc' | 'desc'; nulls?: 'first' | 'last' }[]
  filter: FilterNode | null // and, or, not, and leaves: { column, op, value }
  search?: string // the quick filter
  group: { by: string[]; keys: unknown[] } // keys.length is the level
  aggregate: { column: string; fn: string; as?: string }[]
  pivot?: { by: string[]; values: { column: string; fn: string }[] }
  columns?: string[]
  count?: boolean
  tree?: { keys: (string | number | boolean)[] } // tree data: the path of row keys
}
```

- An offset range (`start`, `end`) is for the infinite and server models. A cursor range
  (`after`, `before`, `limit`) is for deep scroll and lists.
- The filter is one typed tree. The op list is closed. The ops are `eq`, `ne`, `lt`, `lte`,
  `gt`, `gte`, `in`, `notIn`, `contains`, `startsWith`, `endsWith`, `blank`, `notBlank`,
  `between` and `inRange`.
- When `keys.length < by.length`, the request is for group rows. Else it is for leaf rows.
- With `tree`, the request is for one level of tree data. `keys` is the path of row keys from a
  root to the parent row. Empty `keys` gives the roots. `tree` cannot have group levels, a pivot
  or aggregates. A server that does not know `tree` rejects it with `unknown_key`.

The [data sources example](/data/data-sources.md) shows the real request that the grid sends.

## The response

```ts
interface RowsResponse<Row> {
  rows: Row[]
  count?: number
  cursor?: { next?: string; prev?: string }
  pivotColumns?: PivotColumn[]
  total?: Record<string, unknown>
}
```

A group row has `$count`, the number of its rows. `total` is the grand total.

A tree row has `$count`, the number of its child rows that match the filter and the quick search.
A row with `$count > 0` can expand. Its group key is its row key.

## Tree data

The allow-list tells the server the shape of the tree. Give one of these two columns:

- `parent: true`: the column holds the key of the parent row, or null for a root. It has the
  type of the key.
- `path: true`: a string column that holds the keys of the ancestors from the root, joined with
  `/`. A root has the empty string. A string key cannot contain `/`, and a number key must be an
  integer.

```ts
const folders: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true },
  { name: 'parent_id', type: 'number', parent: true },
  { name: 'name', type: 'string', sort: true, search: true },
]
```

The server row model loads the children of a tree row when the row expands. Give the model to
the grid as `@rowModel`:

```ts
const rows = ServerRowModel.forGrid({ source, tree: { key: 'id', label: 'name' } })
```

For an AG Grid client, `fromAgGrid(request, { columns, treeData: true })` reads the AG Grid
`groupKeys` as the tree path. `agGridTree('id')` gives the AG Grid options `treeData`,
`isServerSideGroup`, `getServerSideGroupKey` and `getChildCount`. ADR 0022 has every rule.

## The allow-list

The allow-list is the trust boundary. Each column names its type and what a request can do with
it:

```ts
import { parseRowsRequest, type AllowList } from '@ember-lattice/protocol'

const columns: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true },
  { name: 'customer', type: 'string', filter: ['eq', 'contains'], sort: true, search: true },
  { name: 'region', type: 'string', filter: ['eq', 'in'], group: true },
  { name: 'total', type: 'number', filter: ['gt', 'lt'], aggregate: ['sum', 'avg'] },
]

const result = parseRowsRequest(JSON.parse(body), columns)
if (!result.ok) return reply(400, { errors: result.errors })
```

Limit the body size before you parse it. The parser also has hard limits. A filter has a maximum
depth of 16 and a maximum of 256 nodes. A list has a maximum of 1,000 items, and a sort has a
maximum of 16 items. A page has a maximum of 10,000 rows. A pivot has a maximum of 200 distinct
values, and a tree has a maximum depth of 16.

## Edits and live changes

- `RowOp`: `add`, `update` and `remove`. A data source's `mutate(ops)` sends them, and gets a
  `MutateResult` for each op.
- `Transaction`: `add`, `update`, `remove` and an optional `route` (a group path). A server
  pushes transactions to its clients.

## Conformance

`conformance/cases.v1.json` has the conformance cases. The Node and Rails servers pass all of
them. The Python server does not pass the tree data cases yet. Each server runs them in its own test suite.
