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
const rows = new ServerRowModel({ source, table, blockSize: 100 })
```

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

| AG Grid                                      | Lattice                                                                             |
| -------------------------------------------- | ----------------------------------------------------------------------------------- |
| `columnDefs`                                 | Column defs in `constructTable({ columns })`                                        |
| `field`                                      | `accessorKey`                                                                       |
| `valueGetter`                                | `accessorFn`                                                                        |
| `valueFormatter`                             | `meta.lattice.format`                                                               |
| `cellRenderer`                               | `meta.lattice.cell` (a component)                                                   |
| `cellEditor`                                 | `meta.lattice.editor` (a Formwright control)                                        |
| `children` (column groups)                   | `columns`                                                                           |
| `pinned: 'left'`                             | `columnPinning: { start: [...] }` (logical, RTL-aware)                              |
| `rowModelType: 'clientSide'`                 | No `@rowModel`: the table rows                                                      |
| `rowModelType: 'infinite'`                   | `InfiniteRowModel`                                                                  |
| `rowModelType: 'serverSide'`                 | `ServerRowModel`                                                                    |
| `rowModelType: 'viewport'`                   | `ViewportRowModel`                                                                  |
| `applyTransaction`, `applyTransactionAsync`  | The same names, on each row model                                                   |
| `getRowId`                                   | `getRowId` on the table, or `@getRowId` on the grid                                 |
| Grid state API                               | `gridState` and `applyGridState` (`@ember-lattice/state`)                           |
| Quick filter                                 | `QuickFilter` (`@ember-lattice/ui`)                                                 |
| Floating filters                             | `GridFloatingFilter` as the grid `@floatingFilter`                                  |
| Side bar                                     | `SideBar` in the `sideBar` block                                                    |
| Status bar                                   | `StatusBar`                                                                         |
| CSV and Excel export                         | `toCsv` and `toXlsx` (`@ember-lattice/export`)                                      |
| `processCellForClipboard`, copy of SSRM rows | `@onCopyRefused`, `@copyLimit` and `@copyManyRanges`: a copy is complete or refused |
| Sparklines                                   | `LineSparkline` and others (`@ember-lattice/charts`)                                |
| Themes (Quartz, Alpine)                      | The Joinery themes, and the Lattice presets                                         |

## Gaps

Lattice does not have all of AG Grid yet. It does not have these features, or has only a part of them:

- Auto-size and flex column widths.
- Client-side row grouping in the grid, sticky group rows, "show values as", and the pivot UI.
- Tree data in the grid, master/detail, full-width rows, row numbers and notes.
- Row pinning and row drag in the grid.
- Tooltips, locale files, and a "no rows" overlay.
- Rich select, and formulas (the Sheet, M10).

The [parity matrix](/migrate/parity-matrix.md) has every feature, its status and its test.
