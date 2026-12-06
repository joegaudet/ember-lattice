# lattice-grid (Python)

The Python server for the Lattice wire protocol, version 1. It reads a grid request, checks it
against an allow-list, and answers it with SQLAlchemy 2 Core. The protocol and its rules are in
[ADR 0005](https://joegaudet.com/ember-lattice/docs/adr/0005-wire-protocol/index.html).

Part of [Lattice](https://joegaudet.com/ember-lattice/). Not released yet.

## Install

```bash
pip install "lattice-grid[sqlalchemy]"   # SQLAlchemy only
pip install "lattice-grid[postgres]"     # SQLAlchemy and psycopg
```

The parser has no dependencies. Python 3.11 or later.

## The parser

`parse_rows_request(data, columns)` is the trust boundary. It is a port of the TypeScript
`parseRowsRequest`, with the same limits, error codes, paths and messages. It never raises. It
returns a `ParseResult`: `value` is a frozen `RowsRequest`, or `errors` holds the issues.

```python
from lattice_grid import parse_rows_request

result = parse_rows_request(json.loads(body), columns)
if not result.ok:
    return 400, {"errors": [e.to_dict() for e in result.errors]}
```

Limit the request body size before you parse it.

## The SQLAlchemy query

```python
import sqlalchemy as sa
from lattice_grid.sqlalchemy import RowsQuery

columns = [
    {"name": "id", "type": "number", "key": True, "sort": True},
    {"name": "name", "type": "string", "filter": ["eq", "contains"], "sort": True, "search": True},
    {"name": "dept", "type": "string", "group": True, "aggregate": ["count"]},
    {"name": "salary", "type": "number", "filter": ["gt", "lt"], "aggregate": ["sum", "avg"]},
]
people = RowsQuery(people_table, columns=columns)

with engine.connect() as conn:
    body = people.respond(json.loads(request_body), conn)
status = 400 if "errors" in body else 200
```

- The source is a `Table` or a `Select`. Use a `Select` to limit the rows that a user can see.
- `columns` is the allow-list, with the same shape as the TypeScript `ColumnSchema`. Each name
  must be a column of the source.
- `key="id"` names the row id column. Cursor paging needs a key.
- `RowsQuery(...)(data, conn)` returns the response dict, and raises
  `ProtocolValidationError` for a bad request or a bad cursor.
- `RowsQuery.respond(data, conn)` returns the HTTP body: the response, or `{"errors": [...]}`.
  It does not need a web framework.

The query does filters, quick search, sort with null order, group rows with aggregates and
`$count`, leaf rows under group keys, pivot, offset and cursor paging, `count` and the grand
total. Postgres uses `FILTER (WHERE ...)` for pivot cells. Other databases use `CASE`.

### Security

- Only allow-listed column names go into SQL, as SQLAlchemy columns.
- Every client value is a bound parameter: filter values, group keys, search text and cursor
  values. The query never uses `text()`.
- Every SQL label is a name that the query makes (`c0`, `a1`, `p2`). An aggregate `as` never
  goes into SQL.
- The query checks each cursor value against the type of its sort column.
- The parser rejects every string that holds U+0000 (`bad_string`). Postgres cannot store it.
- Before it builds the pivot SQL, the query counts the distinct `pivot.by` values. When there
  are more than 200, it rejects the request with `pivot_too_wide`.

### Database rules

- Strings sort in binary order: `COLLATE "C"` on Postgres, `BINARY` on SQLite, `utf8mb4_bin`
  on MySQL. On MySQL, `eq`, `in` and groups use the collation of the column. Use a binary
  collation on the column to make `eq` case-sensitive. The tests do not run on MySQL yet.
- SQLite must be version 3.30 or later, for `NULLS LAST`.
- Nulls are last by default, in both directions. MySQL does not have `NULLS LAST`, so the query
  sorts by `col IS NULL` first.
- `contains`, `startsWith` and `endsWith` ignore case, and `%`, `_` and `\` are literal.
- Use a `Date` or `DateTime` column for a `date` protocol column. On a `Date` column, a date-time
  value that is not midnight UTC gets the correct bounds (for example, `gte 2021-11-30T12:00Z`
  is `>= 2021-12-01`). A naive `DateTime` column holds UTC.

## Django

There is no `QuerySet` adapter yet. A thin adapter must compile a `QuerySet` into SQLAlchemy, or
it must use a second query engine on the Django ORM that also passes the conformance suite.
Django apps use the SQLAlchemy path. Make a SQLAlchemy engine with the database settings of the
Django app. Then make a `Table` with the columns of the model:

```python
table = sa.Table(Person._meta.db_table, sa.MetaData(), autoload_with=engine)
```

## FastAPI

FastAPI apps use the SQLAlchemy path. In this example, `engine`, `people_table` and `columns`
are as in "The SQLAlchemy query". `people_table` also has an `account_id` column.
`current_account` is the auth dependency of your app. It gives the account of the user.

```python
import json
from typing import Annotated, Any

import sqlalchemy as sa
from fastapi import Depends, FastAPI, Request
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import JSONResponse
from lattice_grid import ProtocolIssue
from lattice_grid.sqlalchemy import RowsQuery

MAX_BODY = 1_000_000

app = FastAPI()


async def read_body(request: Request) -> bytes | None:
    """The body, or None when it has more than MAX_BODY bytes."""
    body = bytearray()
    async for chunk in request.stream():
        body += chunk
        if len(body) > MAX_BODY:
            return None
    return bytes(body)


def error(code: str, message: str) -> JSONResponse:
    issue = ProtocolIssue(path="", code=code, message=message)
    return JSONResponse({"errors": [issue.to_dict()]}, status_code=400)


@app.post("/people/rows")
async def people_rows(
    request: Request, account_id: Annotated[int, Depends(current_account)]
) -> JSONResponse:
    body = await read_body(request)
    if body is None:
        return error("too_long", f"at most {MAX_BODY} bytes")
    try:
        data = json.loads(body)
    except RecursionError:
        return error("too_deep", "JSON nesting is too deep")
    except ValueError:
        return error("invalid", "must be JSON")
    visible = sa.select(people_table).where(people_table.c.account_id == account_id)
    rows = RowsQuery(visible, columns=columns, key="id")

    def respond() -> dict[str, Any]:
        with engine.connect() as conn:
            return rows.respond(data, conn)

    answer = await run_in_threadpool(respond)
    return JSONResponse(answer, status_code=400 if "errors" in answer else 200)
```

- The route stops reading at `MAX_BODY` bytes, so a large body does not go into memory. The
  limit, the codes and the messages are the same as those of `respond` in the Ruby gem.
- The `Select` limits the rows to the account of the user. Filters, groups and totals use only
  these rows. `account_id` is not in `columns`, so the client cannot read it, filter on it or
  sort on it.
- `RowsQuery` uses a sync `Connection`. The route runs the query in the thread pool, so the
  query does not stop the event loop.

To mount `CollabWebSocket` (see "The collab server"), give it the socket from a WebSocket route:

```python
from fastapi import WebSocket
from lattice_grid.collab import DocServer, MemoryStore
from lattice_grid.collab.asgi import CollabWebSocket
from lattice_grid.collab.ironcalc import IronCalcEngine

collab = CollabWebSocket(DocServer(store=MemoryStore(), engine=IronCalcEngine))


@app.websocket("/collab", dependencies=[Depends(current_account)])
async def collab_socket(websocket: WebSocket) -> None:
    await collab(websocket.scope, websocket.receive, websocket.send)
```

- The dependencies run before the socket gets to `collab`. To refuse the socket, raise
  `WebSocketException(code=status.WS_1008_POLICY_VIOLATION)` in a dependency. The server trusts
  the client ID of the join.
- A dependency of a WebSocket route cannot take a `Request`. Give `current_account` an
  `HTTPConnection` (from `fastapi.requests`): it works for HTTP and for WebSocket routes.
- Do not accept the socket in the route. `collab` accepts it.

### JSON:API for WarpDrive

`@ember-lattice/data-warp-drive` reads a JSON:API collection. A FastAPI app can serve one with
[millwork-fastapi](https://github.com/joegaudet/millwork/tree/main/python/millwork-fastapi). It is
a thin layer on fastapi-jsonapi and its SQLAlchemy data layer. In this example, `app`,
`people_table` and `current_account` are as above. `async_engine` is an async engine
(`create_async_engine`) on the same database.

```python
from collections.abc import AsyncIterator
from typing import Any, ClassVar

from millwork_fastapi import ApplicationBuilder, BaseModel, Operation, OperationConfig, View

# isort: split

import sqlalchemy as sa
from fastapi import Depends
from pydantic import ConfigDict
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker
from sqlalchemy.orm import DeclarativeBase


class Base(DeclarativeBase):
    pass


class Person(Base):
    __table__ = people_table


class PersonSchema(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    name: str | None = None
    dept: str | None = None
    salary: int | None = None


sessions = async_sessionmaker(async_engine, expire_on_commit=False)


async def get_session() -> AsyncIterator[AsyncSession]:
    async with sessions() as session:
        yield session


class PeopleDependencies(BaseModel):
    model_config = ConfigDict(arbitrary_types_allowed=True)

    session: AsyncSession = Depends(get_session)
    account_id: int = Depends(current_account)


def people_kwargs(view: View, dto: PeopleDependencies) -> dict[str, Any]:
    visible = sa.select(Person).where(Person.account_id == dto.account_id)
    return {"session": dto.session, "query": visible}


class PeopleView(View):
    operation_dependencies: ClassVar[dict[Operation, OperationConfig]] = {
        Operation.ALL: OperationConfig(
            dependencies=PeopleDependencies, prepare_data_layer_kwargs=people_kwargs
        ),
    }


builder = ApplicationBuilder(app)
builder.add_resource(
    path="/api/people",
    tags=["people"],
    resource_type="person",
    view=PeopleView,
    model=Person,
    schema=PersonSchema,
    operations=[Operation.GET_LIST],
)
builder.initialize()
```

`GET /api/people?sort=-salary&filter[dept]=eng&page[number]=1&page[size]=1` gets the first page
of the account (the links are cut short here):

```json
{
  "data": [
    { "type": "person", "attributes": { "name": "Grace", "dept": "eng", "salary": 120 }, "id": "3" }
  ],
  "jsonapi": { "version": "1.0" },
  "meta": { "count": 2, "totalPages": 2, "total": 2 },
  "links": { "self": "...", "first": "...", "last": "...", "next": "...", "prev": null }
}
```

- Import `millwork_fastapi` before anything imports `fastapi_jsonapi`.
- `operations=[Operation.GET_LIST]` adds only the list route.
- The `query` of `people_kwargs` limits the rows to the account of the user. The filters, the
  pages and `meta.total` use only these rows.
- `account_id` is not in `PersonSchema`. So `filter[account_id]` and `sort=account_id` get a 400
  JSON:API error.
- `sort` takes `-` for a descending column. `filter[column]=value` is an `eq` filter.
- Each link is a full URL. It keeps the other query parameters. `next` is `null` on the last
  page.
- The ids are strings, as JSON:API requires.
- millwork-fastapi needs Python 3.11 or later. It is not on PyPI yet. Install it from Git, as its
  README shows.

On the Ember side, `buildRequest` makes the first page. The data source then follows
`links.next` and `links.prev`, and reads `meta.total` as the count:

```ts
import type { FilterNode } from '@ember-lattice/protocol'
import { warpDriveDataSource } from '@ember-lattice/data-warp-drive'

// filter[column]=value is an "eq" filter. This API takes "eq" filters, joined with "and".
function addFilters(node: FilterNode | null, query: URLSearchParams) {
  if (node === null) return
  if (node.op === 'and') for (const child of node.nodes) addFilters(child, query)
  else if (node.op === 'eq') query.set(`filter[${node.column}]`, String(node.value))
  else throw new Error(`/api/people has no "${node.op}" filter`)
}

const source = warpDriveDataSource({
  store,
  buildRequest: request => {
    const query = new URLSearchParams()
    const sort = request.sort.map(s => (s.dir === 'desc' ? '-' : '') + s.column).join(',')
    if (sort) query.set('sort', sort)
    addFilters(request.filter, query)
    query.set('page[number]', '1')
    query.set('page[size]', String('limit' in request.range ? request.range.limit : 100))
    return {
      url: `/api/people?${query}`,
      method: 'GET',
      headers: new Headers({ accept: 'application/vnd.api+json' }),
    }
  },
})
```

Use the source with `CursorRowModel`. Each block after the first one requests the `links.next`
URL of the block before it.

## The collab server

`lattice_grid.collab` is a port of the Node op log server (`createDocServer`, ADR 0016). It has
the same wire format, the same limits and error messages, and the same conflict rules. The
tests compare it with the Node server on a shared fixture.

```python
from lattice_grid.collab import DocServer, MemoryStore
from lattice_grid.collab.asgi import CollabWebSocket
from lattice_grid.collab.ironcalc import IronCalcEngine

server = DocServer(store=MemoryStore(), engine=IronCalcEngine)
await server.create("d1", {"sheets": [...]})
app = CollabWebSocket(server, max_bytes=1_000_000)  # a plain ASGI app
```

- `parse_client_message(data)` is the trust boundary. It never raises.
- `DocServer.connect(send)` gives a `Connection`. Call `receive(message)` for each message, in
  order, and `close()` at the end. `send` gets each server message as a dict.
- `CollabStore` is a protocol with async methods. `MemoryStore` is for tests and one process.
- `CollabWebSocket` is an ASGI app for the `websocket` scope. Mount it in Starlette with
  `WebSocketRoute("/collab", app)`. For FastAPI, see "FastAPI". Authenticate the socket before
  it gets to the app: the server trusts the client ID of the join.

### The formula engine

`IronCalcEngine` runs the IronCalc WASI module of ADR 0007 and ADR 0020 with `wasmtime`.
Install the `collab` extra. The wheel has the module. The engine finds it in this order:

1. `IronCalcEngine(wasm=path_or_bytes)`.
2. The `LATTICE_IRONCALC_WASM` environment variable.
3. The file `lattice_grid/collab/ironcalc.wasm` in the package.

The process compiles the module one time (about 1 s). The engine keeps the workbook between
submits and applies each submit with one `ic_apply_batch` call: about 5 ms for each submit at
10,000 cells. The recalc runs in the event loop.

To make the shared fixture again after a change to the Node server, run this command from the
repo root:

```bash
volta run --node 24.11.1 node python/lattice-grid/tests/fixtures/collab_fixture.mjs
```

## Checks

The collab tests need the IronCalc module. Build it first; the tests find it in `target/`. The
sdist and wheel builds need the module in the package, so copy it there, as CI does:

```bash
(cd ../../wasm/ironcalc-wasi && cargo build --release --target wasm32-wasip1)
cp ../../wasm/ironcalc-wasi/target/wasm32-wasip1/release/ironcalc_wasi.wasm src/lattice_grid/collab/ironcalc.wasm
python3.11 -m venv .venv
.venv/bin/pip install -e '.[collab]' sqlalchemy "psycopg[binary]" pytest hypothesis fastapi httpx2 aiosqlite \
  "millwork-fastapi @ git+https://github.com/joegaudet/millwork@6638bdcf317b4564c1267cd43237d589e6009909#subdirectory=python/millwork-fastapi" ruff mypy build
.venv/bin/ruff check
.venv/bin/ruff format --check
.venv/bin/mypy
.venv/bin/pytest
.venv/bin/python -m build
```

The tests run every case of `packages/protocol/conformance/cases.v1.json` on SQLite. To run
them on Postgres also, set `LATTICE_TEST_POSTGRES_URL`. The database name must start with
`lattice_test_py`. The tests make that database and drop it after the run.

```bash
LATTICE_TEST_POSTGRES_URL='postgresql+psycopg://user@/lattice_test_py?host=/tmp' .venv/bin/pytest
```
