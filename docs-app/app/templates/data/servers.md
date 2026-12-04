# Servers

Three server packages answer the Lattice protocol from SQL. All three pass the same conformance
suite and follow the same rules:

1. Allow-list every column, aggregate function and op. The allow-list is the trust boundary.
2. Bind every value as a parameter. A client string never goes into the SQL text.
3. Answer with group rows when `keys.length < by.length`, else with leaf rows.
4. Pivot with `FILTER (WHERE ...)` on Postgres, and `CASE` on other databases.
5. Use keyset paging when the request has a cursor.
6. Count only when the request asks for it, or for the last page.

## Node

`@ember-lattice/server` uses Kysely, for Postgres, SQLite and MySQL.

```bash
pnpm add @ember-lattice/server @ember-lattice/protocol kysely
```

```ts
import { ProtocolValidationError } from '@ember-lattice/protocol'
import { createRowsHandler } from '@ember-lattice/server'

const rows = createRowsHandler({ db, table: 'orders', columns, key: 'id', dialect: 'postgres' })

app.use(express.json({ limit: '100kb' }))
app.post('/orders/rows', async (req, res, next) => {
  try {
    res.json(await rows(req.body))
  } catch (e) {
    if (e instanceof ProtocolValidationError) res.status(400).json({ errors: e.errors })
    else next(e)
  }
})
```

On Postgres, set the session time zone to UTC (`options: '-c TimeZone=UTC'` in the `pg` pool).
No test runs the MySQL SQL against a server yet.

## Rails

The gem `lattice-grid` answers from an ActiveRecord relation. It needs Ruby 3.2 and
ActiveRecord 7.1 or later.

```ruby
gem "lattice-grid"
```

```ruby
class OrdersController < ApplicationController
  include Lattice::Grid::Controller

  COLUMNS = [
    { name: "id", type: :number, filter: %i[eq in], sort: true },
    { name: "customer", type: :string, filter: %i[eq contains], sort: true, search: true },
    { name: "total", type: :number, filter: %i[gt lt], sort: true, aggregate: %i[sum avg] }
  ].freeze

  def rows
    render_lattice(Order.where(account: current_account), columns: COLUMNS, key: "id")
  end
end
```

Keep the tenant conditions in the relation. The gem adds its conditions to them. It rejects a
body larger than 1 MB.

## Python

The PyPI package `lattice-grid` answers with SQLAlchemy 2 Core. It needs Python 3.11 or later.

```bash
pip install "lattice-grid[postgres]"
```

```python
from lattice_grid.sqlalchemy import RowsQuery

orders = RowsQuery(orders_table, columns=columns, key="id")

with engine.connect() as conn:
    body = orders.respond(json.loads(request_body), conn)
status = 400 if "errors" in body else 200
```

The source can be a `Table` or a `Select`. Use a `Select` to limit the rows that a user can see.
`respond` needs no web framework.

## A live demo server

The guide has no hosted server (ADR 0025). The examples and [the demos](/demos/every-collection.md)
answer each request in the page. The real protocol code (`parseRowsRequest` and the reference
`evaluate`) runs in a Web Worker.
