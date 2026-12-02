# Parity Matrix

This matrix compares the features of AG Grid 36.3.0 with Lattice. **C** is AG Grid Community.
**E** is AG Grid Enterprise. Lattice gives all of them under the MIT license, when they are done.

- **done**: the feature works, and the test in the "Test" column covers it. The paths are in the
  Lattice repository.
- **partial**: a part works. The note tells which part is not done.
- **planned**: not done yet.

## Totals

| Status  | Features |
| ------- | -------- |
| done    | 45       |
| partial | 14       |
| planned | 19       |
| all     | 78       |

One AG Grid feature is not in the matrix: the AI toolkit (E). Marquetry covers it, so it is not
applicable to Lattice.

## Columns

| AG Grid feature              | Lattice | Test                                              | Note                                                                                                       |
| ---------------------------- | ------- | ------------------------------------------------- | ---------------------------------------------------------------------------------------------------------- |
| Column defs (C)              | done    | `packages/core/tests/unit/core/columns`           | —                                                                                                          |
| Column data types (C)        | partial | `packages/core/tests/unit/fns`                    | Sort, filter and aggregation functions by name. The built-in column types (money, enum, date) are planned. |
| Auto-generated columns (C)   | planned | —                                                 | —                                                                                                          |
| Header groups (C)            | done    | `test-app/tests/grid/headers-test.gts`            | —                                                                                                          |
| Resize (C)                   | done    | `test-app/tests/grid/resize-test.gts`             | Pointer and keyboard.                                                                                      |
| Auto-size (C)                | planned | —                                                 | The engine has no auto-size.                                                                               |
| Flex widths (C)              | planned | —                                                 | —                                                                                                          |
| Move (C)                     | done    | `test-app/tests/grid/reorder-test.gts`            | Drag a header.                                                                                             |
| Pin (C)                      | done    | `test-app/tests/grid/columns-test.gts`            | Start and end, LTR and RTL.                                                                                |
| Cell and row spanning (C)    | partial | `packages/core/tests/unit/features/cell-spanning` | The engine has the feature. The grid spans header groups only.                                             |
| Aligned grids (C)            | planned | —                                                 | —                                                                                                          |
| Header edit (E)              | planned | —                                                 | —                                                                                                          |
| Column menu (E)              | done    | `test-app/tests/ui/column-menu-test.gts`          | —                                                                                                          |
| Side bar and tool panels (E) | partial | `test-app/tests/ui/columns-panel-test.gts`        | Columns and filters panels. No value zone and no pivot zone.                                               |
| Calculated columns (E)       | planned | —                                                 | —                                                                                                          |

## Row models

| AG Grid feature                                         | Lattice | Test                                    | Note                                                  |
| ------------------------------------------------------- | ------- | --------------------------------------- | ----------------------------------------------------- |
| Client (C)                                              | done    | `test-app/tests/grid/render-test.gts`   | —                                                     |
| Infinite (C)                                            | done    | `test-app/tests/data/infinite-test.gts` | Also a cursor model for keyset paging.                |
| Server-side: lazy groups, transactions, grand total (E) | done    | `test-app/tests/data/server-test.gts`   | —                                                     |
| Server-side tree data (E)                               | planned | —                                       | —                                                     |
| Viewport (E)                                            | done    | `test-app/tests/data/viewport-test.gts` | 1,000 updates a second, no dropped frames (ADR 0010). |

## Data

| AG Grid feature                   | Lattice | Test                                                 | Note                                                                                   |
| --------------------------------- | ------- | ---------------------------------------------------- | -------------------------------------------------------------------------------------- |
| Sort and multi-sort (C)           | done    | `test-app/tests/grid/sorting-test.gts`               | —                                                                                      |
| Text, number and date filters (C) | done    | `test-app/tests/ui/filters-test.gts`                 | —                                                                                      |
| BigInt filter (C)                 | planned | —                                                    | —                                                                                      |
| Custom filters (C)                | done    | `packages/core/tests/unit/features/column-filtering` | A filter function by name, as in TanStack.                                             |
| Floating filters (C)              | done    | `test-app/tests/ui/grid-wiring-test.gts`             | —                                                                                      |
| External filter (C)               | partial | `packages/core/tests/unit/features/global-filtering` | No hook of its own. Use a filter function or the data source.                          |
| Quick filter (C)                  | done    | `test-app/tests/ui/quick-filter-test.gts`            | —                                                                                      |
| Set and multi filters (E)         | done    | `test-app/tests/ui/filters-test.gts`                 | —                                                                                      |
| Group filter (E)                  | planned | —                                                    | —                                                                                      |
| Advanced filter builder (E)       | done    | `test-app/tests/ui/advanced-filter-test.gts`         | —                                                                                      |
| Row grouping (E)                  | partial | `test-app/tests/data/server-test.gts`                | Groups from a row model. The grid does not show client groups yet.                     |
| Sticky group rows (E)             | planned | —                                                    | —                                                                                      |
| Aggregation (E)                   | done    | `test-app/tests/data/server-test.gts`                | Group sums and the grand total.                                                        |
| "Show values as" (E)              | planned | —                                                    | —                                                                                      |
| Pivot (E)                         | partial | `test-app/tests/data/server-test.gts`                | The protocol, the servers and the grid result columns. No pivot state and no pivot UI. |
| Tree data (E)                     | partial | `packages/core/tests/unit/features/row-expanding`    | The engine expands sub rows. The grid does not show a client tree yet.                 |
| Master/detail (E)                 | planned | —                                                    | —                                                                                      |
| Full-width rows (C)               | planned | —                                                    | —                                                                                      |
| Row pinning (C)                   | partial | `packages/core/tests/unit/features/row-pinning`      | The engine has the feature. The grid does not show pinned rows yet.                    |
| Row drag (C)                      | partial | `test-app/tests/board/pointer-test.gts`              | Drag between board lanes. No row drag in the grid yet.                                 |
| Auto row height (C)               | partial | `test-app/tests/list/render-test.gts`                | The list measures each item. The grid has a fixed row height.                          |
| Pagination (C)                    | done    | `packages/core/tests/unit/features/row-pagination`   | —                                                                                      |
| Find (E)                          | done    | `test-app/tests/ui/grid-wiring-test.gts`             | —                                                                                      |
| Notes (E)                         | planned | —                                                    | The sheet model has notes. The grid has none.                                          |
| Row numbers (E)                   | planned | —                                                    | —                                                                                      |

## Selection and editing

| AG Grid feature             | Lattice | Test                                             | Note                                          |
| --------------------------- | ------- | ------------------------------------------------ | --------------------------------------------- |
| Row selection (C)           | done    | `test-app/tests/grid/selection-test.gts`         | —                                             |
| Cell range selection (E)    | done    | `test-app/tests/editing/range-test.gts`          | —                                             |
| Fill handle (E)             | done    | `test-app/tests/editing/clipboard-fill-test.gts` | —                                             |
| Built-in editors (C)        | done    | `test-app/tests/editing/cell-edit-test.gts`      | Text, number, date, select and checkbox.      |
| Rich select (E)             | planned | —                                                | —                                             |
| Full-row and popup edit (C) | done    | `test-app/tests/editing/row-popup-edit-test.gts` | —                                             |
| Validation (C)              | done    | `test-app/tests/editing/cell-edit-test.gts`      | Standard Schema.                              |
| Undo and redo (C)           | done    | `test-app/tests/editing/batch-undo-test.gts`     | —                                             |
| Batch edit (E)              | done    | `test-app/tests/editing/batch-undo-test.gts`     | —                                             |
| Clipboard (E)               | done    | `test-app/tests/editing/clipboard-fill-test.gts` | —                                             |
| Formulas (E)                | planned | —                                                | The Sheet (M10). The IronCalc adapter exists. |

## Output and UI

| AG Grid feature                   | Lattice | Test                                           | Note                                                  |
| --------------------------------- | ------- | ---------------------------------------------- | ----------------------------------------------------- |
| CSV (C)                           | done    | `packages/export/tests/csv.test.ts`            | —                                                     |
| Excel (E)                         | done    | `packages/export/tests/xlsx.test.ts`           | Through IronCalc.                                     |
| PDF (E)                           | done    | `packages/export/tests/pdf.test.ts`            | —                                                     |
| Integrated charts (E)             | partial | `test-app/tests/charts/lattice-chart-test.gts` | A chart of the rows. No chart menu from a range.      |
| Sparklines (E)                    | done    | `test-app/tests/charts/sparkline-test.gts`     | —                                                     |
| Status bar (E)                    | done    | `test-app/tests/ui/chrome-test.gts`            | —                                                     |
| Context menu (E)                  | done    | `test-app/tests/ui/context-menu-test.gts`      | —                                                     |
| Toolbar (E)                       | done    | `test-app/tests/ui/chrome-test.gts`            | —                                                     |
| Tooltips (C)                      | planned | —                                              | —                                                     |
| Overlays: loading and no rows (C) | partial | `test-app/tests/list/load-test.gts`            | Loading rows. No "no rows" overlay.                   |
| Skeleton cells (C)                | done    | `test-app/tests/data/infinite-test.gts`        | —                                                     |
| Keyboard (C)                      | done    | `test-app/tests/grid/keyboard-test.gts`        | —                                                     |
| ARIA (C)                          | done    | `test-app/tests/grid/render-test.gts`          | An axe audit ends every test.                         |
| Touch (C)                         | partial | `test-app/tests/board/pointer-test.gts`        | Touch drag on the board. No touch tests for the grid. |
| RTL (C)                           | done    | `test-app/tests/grid/columns-test.gts`         | —                                                     |
| Locale (C)                        | planned | —                                              | —                                                     |
| Grid state API (C)                | done    | `test-app/tests/state/persist-test.gts`        | —                                                     |

## Theming

| AG Grid feature                         | Lattice | Test                                          | Note                           |
| --------------------------------------- | ------- | --------------------------------------------- | ------------------------------ |
| Themes, dark mode and high contrast (C) | done    | `packages/theme/tests-browser/theme.test.mjs` | The Joinery themes and styles. |

## Performance

| AG Grid feature                      | Lattice | Test                                     | Note                                  |
| ------------------------------------ | ------- | ---------------------------------------- | ------------------------------------- |
| Row and column virtualization (C)    | done    | `test-app/tests/grid/render-test.gts`    | —                                     |
| Row buffer (C)                       | done    | `test-app/tests/grid/recycling-test.gts` | `@overscan`.                          |
| Change detection and value cache (C) | partial | `packages/core/tests/reactivity`         | One tag for each row. No value cache. |
| Async transactions (C)               | done    | `packages/data/tests/batch.test.ts`      | `applyTransactionAsync`.              |

## How the matrix stays true

The plan (section 13) asks for one row for each AG Grid module, with a link to its test and its
guide page. CI must fail when a row says "done" and has no test. That check is not built yet.
