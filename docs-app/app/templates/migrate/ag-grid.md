# Migrate from AG Grid

## Keep the server

Most AG Grid apps with big data use the server-side row model (SSRM). You can move the client to
Lattice and keep the server as it is. `@ember-lattice/data-ag-grid` sends AG Grid requests and
reads AG Grid replies:

```ts
import { agGridDataSource } from '@ember-lattice/data-ag-grid'
import { ServerRowModel } from '@ember-lattice/data'

// A server that takes the AG Grid request as a JSON POST and sends LoadSuccessParams:
const source = agGridDataSource({ url: '/ssrm', getRowId: row => String(row.id) })
const rows = ServerRowModel.forGrid({ source, blockSize: 100 })
```

Give `rows` to the grid as `@rowModel`. The grid makes the model from its table.

Or move the server to the Lattice protocol, and keep the AG Grid client for a time. On the
server, `fromAgGrid` translates the AG Grid request, with either filter grammar, into a Lattice
request. `toAgGrid` translates the reply back:

<Example @name="migrate-ag-grid" @title="An AG Grid request in the Lattice protocol" @fullWidth={{true}} />

Do not trust the translated request yet. The server must still call `parseRowsRequest` with its
allow-list.

### What the translator does not map

- A cursor range: AG Grid has no cursors. Use the infinite or the server row model.
- `nulls: 'first'` in a sort.
- A `null` group key.
- Quick search: the AG Grid request has no field for it.
- A `not` node, except around `contains` (`notContains`).

## Feature map

| AG Grid                                     | Lattice                                                   |
| ------------------------------------------- | --------------------------------------------------------- |
| `columnDefs`                                | `<g.Column>` declarations in the block of the grid        |
| `rowData`                                   | `@data`                                                   |
| `field`                                     | `@field`                                                  |
| `valueGetter`                               | `@value`                                                  |
| `valueFormatter`                            | `@format`                                                 |
| `cellRenderer`                              | A `<:cell>` block, or a component as `@cell`              |
| `cellEditor`                                | `@editor` (a Formwright control), or an `<:editor>` block |
| `sortable`, `resizable`                     | `@sortable`, `@resizable`                                 |
| `children` (column groups)                  | `<g.ColumnGroup>`                                         |
| `pinned: 'left'`                            | `@pinned='start'` (logical, RTL-aware)                    |
| `rowModelType: 'clientSide'`                | `@data`, and no `@rowModel`                               |
| `rowModelType: 'infinite'`                  | `InfiniteRowModel`                                        |
| `rowModelType: 'serverSide'`                | `ServerRowModel`                                          |
| `rowModelType: 'viewport'`                  | `ViewportRowModel`                                        |
| `applyTransaction`, `applyTransactionAsync` | The same names, on each row model                         |
| `getRowId`                                  | `@getRowId` on the grid                                   |
| Grid state API                              | `gridState` and `applyGridState` (`@ember-lattice/state`) |
| Quick filter                                | `QuickFilter` (`@ember-lattice/ui`)                       |
| Floating filters                            | `GridFloatingFilter` as the grid `@floatingFilter`        |
| Side bar                                    | `SideBar` in the `sideBar` block                          |
| Status bar                                  | `StatusBar` in the `statusBar` block                      |
| CSV and Excel export                        | `toCsv` and `toXlsx` (`@ember-lattice/export`)            |
| Sparklines                                  | `LineSparkline` and others (`@ember-lattice/charts`)      |
| Themes (Quartz, Alpine)                     | The Joinery themes, and the Lattice presets               |

Each argument of `<g.Column>` gives one key of a TanStack column def, for example
`accessorKey` or `meta.lattice.format`. [Engine API](/features/engine-api.md) has the map. Use the
engine form for columns that code makes at run time.

## Gaps

Lattice does not have all of AG Grid yet. It does not have these features, or has only a part of them:

- Auto-size and flex column widths.
- Client-side row grouping in the grid, sticky group rows, "show values as", and the pivot UI.
- Tree data in the grid, master/detail, full-width rows, row numbers and notes.
- Row pinning and row drag in the grid.
- Tooltips, locale files, and a "no rows" overlay.
- Rich select, and formulas (the Sheet, M10).

The [parity matrix](/migrate/parity-matrix.md) has every feature, its status and its test.
