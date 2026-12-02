# The Protocol

The Lattice wire protocol, version 1, is one request and one response for every row model and
every server. `@ember-lattice/protocol` has the types, a JSON Schema for each message, the
request parser, a reference evaluator and a conformance suite. It is plain TypeScript, with no
Ember and no runtime dependencies. ADR 0005 has every rule.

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
}
```

- An offset range (`start`, `end`) is for the infinite and server models. A cursor range
  (`after`, `before`, `limit`) is for deep scroll and lists.
- The filter is one typed tree. The op list is closed: `eq`, `ne`, `lt`, `lte`, `gt`, `gte`,
  `in`, `notIn`, `contains`, `startsWith`, `endsWith`, `blank`, `notBlank`, `between` and
  `inRange`.
- When `keys.length < by.length`, the request is for group rows. Else it is for leaf rows.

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

Limit the body size before you parse it. The parser also has hard limits: a filter depth of 16,
256 filter nodes, 1,000 items in a list, 16 sort items, 10,000 rows in one page, and 200
distinct pivot values.

## Edits and live changes

- `RowOp`: `add`, `update` and `remove`. A data source's `mutate(ops)` sends them, and gets a
  `MutateResult` for each op.
- `Transaction`: `add`, `update`, `remove` and an optional `route` (a group path). A server
  pushes transactions to its clients.

## Conformance

`conformance/cases.v1.json` has the conformance cases. The Node, Rails and Python servers all
pass them. Each server runs them in its own test suite.
