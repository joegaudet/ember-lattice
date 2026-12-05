# State and Views

## The state

`gridState(table, host?)` reads the state of a grid as JSON. `applyGridState(table, state, host?)`
sets it back. The state has a schema version, `v`. It also has these keys: `columnOrder`,
`columnPinning`, `columnSizing`, `columnVisibility`, `sorting`, `columnFilters`,
`globalFilter`, `grouping`, `expanded`, `rowSelection`, `pagination`, `scroll` and
`activeCell`. The state has a key only when the table has the feature of that key. The last two
keys come from the Grid, through a `stateHost`.

## Save and load

`persistGridState(handle, { key, stores })` loads the state from the first store that has one.
Then it saves each change to all the stores, after a debounce of 300 ms. A store keeps only the
keys that are different from the defaults.

Make the handle with `LatticeGrid.stateHost()`, and give it to the grid as `@stateHost`. The
handle gets the table when the grid makes it. The handle also keeps the scroll and the active
cell. In the engine form, give the table in place of the handle.

In the example, sort a column. Hide the customer column. Then click "Reload the grid". The new
grid gets its state back from the store.

<Example @name="state-views" @title="The state comes back after a reload" @fullWidth={{true}} />

Call `persistGridState` before the grid renders. A sync store (the URL, localStorage) then
applies after the first render of the grid, before the first paint.

## Stores

| Store                           | Where the state goes                                        |
| ------------------------------- | ----------------------------------------------------------- |
| `urlStore({ router })`          | One query param. The value is short and stable (base64url). |
| `localStore({ prefix })`        | localStorage. It never throws, also in private mode.        |
| `serverStore(source, { view })` | Saved views on a server: personal, shared and locked views. |

With the Ember router, the route must declare the query param. Ember drops a query param that no
controller declares.

## Views

`serverStore` keeps saved views through a `ViewSource`: `listViews()`, `saveView(view)` and
`deleteView(id)`.

- The automatic save writes only the personal view. It never writes over a locked view.
- `saveView(key, { name, scope: 'shared', state })` saves a view for everyone. Only an explicit
  call does this.

`resolveState({ url, personal, shared, defaults })` gives the state to show. The first available
layer gives the full state. The order is the URL, then the personal view, then the shared view.
Thus a shared link shows the same grid to each person.

## Migrations

`migrate(state)` upgrades an old state one version at a time. Then it checks each key. It drops
an unknown key or a key with a bad value, and it shows a warning. The input can come from a URL.
Thus the migration never drops the full state for one bad key, and never throws.
