# Grid UI

`@ember-lattice/ui` has the chrome around a grid: filter UIs, the quick filter, the advanced
filter builder, the column menu, the context menu, the columns panel, the side bar, the status
bar, the toolbar and find.

## Configure the table

Every filter UI writes a filter node of the Lattice protocol as the column filter value. One
filter function, `node`, applies all of them:

```ts
import { globalFilterFn, latticeFilterFns } from '@ember-lattice/ui'

const features = tableFeatures({
  // ...the filtering, faceting and global filtering features and row models
  filterFns: latticeFilterFns,
})
const table = constructTable({ features, columns, data, globalFilterFn })
```

Give each column `filterFn: 'node'`, and the filter UI in `meta.latticeUi.filter`: `text`,
`number`, `date` or `set`. The client filter and the server use the same filter grammar, so the
rows agree.

## Filters, the quick filter and the status bar

<Example @name="ui-filters" @title="Floating filters, quick filter, column menu, status bar" @fullWidth={{true}} />

- Give `GridFloatingFilter` to the grid as `@floatingFilter`. It adds a filter row under the
  headers. A number or a date filter takes an op prefix: `>= 10`, `< 2026-11-15`.
- `QuickFilter` searches the text of every column.
- `GridColumnMenu` in `meta.lattice.header` puts a menu button in the header cell. The button is
  not a tab stop. Press F2 on a header to reach it. The menu sorts, pins, hides and groups.
- `StatusBar` counts the total, the filtered and the selected rows.

## The side bar and find

<Example @name="ui-side-bar-find" @title="Side bar and find" @fullWidth={{true}} />

- Put `SideBar` in the `sideBar` block of the grid. It has a columns panel (an APG tree) and a
  filters panel.
- `FindModel` searches the text of each visible cell. Give it to the grid as `@find`: each match
  gets `data-find-match`. Give the grid handle to `FindBar` as `@grid`, and the grid scrolls to
  the current match.

## More components

| Component               | Args                 | Pattern                    |
| ----------------------- | -------------------- | -------------------------- |
| `TextFilter`            | `@column`            | Group of form controls     |
| `NumberFilter`          | `@column`            | Group of form controls     |
| `DateFilter`            | `@column`            | Group of form controls     |
| `SetFilter`             | `@column`            | APG listbox (multi-select) |
| `MultiFilter`           | `@column`, `@join`   | Group of form controls     |
| `AdvancedFilterBuilder` | `@table`, `@onApply` | Form with nested groups    |
| `GridContextMenu`       | `@menu`              | APG menu                   |
| `Toolbar`               | `@table`, `@grid`    | Toolbar with a radio group |

The set filter shows its values in a `LatticeList`, so a long list is virtual.

## Not done yet

- The column menu has no auto-size item, because the engine has no auto-size.
- The columns panel has a row group zone only. It has no value zone and no pivot zone.
