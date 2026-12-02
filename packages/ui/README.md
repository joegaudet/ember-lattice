# @ember-lattice/ui

Grid chrome for Lattice: filter UIs, the quick filter, the advanced filter builder, the column
menu, the columns tool panel, the side bar, the status bar, the toolbar and find.

Part of [Lattice](https://joegaudet.com/ember-lattice/). Not released yet.

## Configure the table

Every filter UI writes a protocol `FilterNode` as the column filter value. One filter function,
`node`, applies all of them. Register it, and give each column `filterFn: 'node'`:

```ts
import { globalFilterFn, latticeFilterFns } from '@ember-lattice/ui'

const features = tableFeatures({
  columnFilteringFeature,
  columnFacetingFeature,
  globalFilteringFeature,
  filteredRowModel: createFilteredRowModel(),
  facetedRowModel: createFacetedRowModel(),
  facetedUniqueValues: createFacetedUniqueValues(),
  filterFns: latticeFilterFns,
  // ...
})

const table = constructTable({ features, columns, data, globalFilterFn })
```

Set the filter UI of a column in `meta.latticeUi.filter`: `text` (the default), `number`,
`date` or `set`.

The quick filter and the advanced filter share the global filter value
(`{ quick, advanced }`). Use `setQuickFilter` and `setAdvancedFilter` to write it, so that one
does not remove the other.

## Components

Each component takes a table or a column as an argument. The app puts it where it must be.

| Component               | Args                   | Pattern                    |
| ----------------------- | ---------------------- | -------------------------- |
| `TextFilter`            | `@column`              | Group of form controls     |
| `NumberFilter`          | `@column`              | Group of form controls     |
| `DateFilter`            | `@column`              | Group of form controls     |
| `SetFilter`             | `@column`              | APG listbox (multi-select) |
| `MultiFilter`           | `@column`, `@join`     | Group of form controls     |
| `ColumnFilter`          | `@column`              | The filter from the meta   |
| `FloatingFilter`        | `@column`              | One text input             |
| `QuickFilter`           | `@table`, `@debounce`  | Search input               |
| `AdvancedFilterBuilder` | `@table`, `@onApply`   | Form with nested groups    |
| `ColumnMenu`            | `@column`              | APG menu button            |
| `ColumnsPanel`          | `@table`               | APG tree                   |
| `SideBar`               | `@table`               | APG tabs                   |
| `StatusBar`             | `@table`, a block      | Plain text                 |
| `Toolbar`               | `@table`, `@grid`      | Toolbar with a radio group |
| `FindBar`               | `@model` (`FindModel`) | Search landmark            |

The set filter shows the values in a `LatticeList`, so a long list is virtualized. The floating
filter takes an op prefix for number and date columns: `>= 10`, `< 2024-01-31`.

## Find

`FindModel` searches the text of each visible cell in the row model. `matchAt(rowId, columnId)`
gives `current`, `match` or nothing. The Grid must put this value on the cell as
`data-find-match`. The Grid does not have this hook yet (see ADR 0013).

## Limits

- The engine has no auto-size. The column menu has no auto-size item.
- The engine has no pivot state, and the aggregation function is a column def option. The
  columns panel has a row group zone only. It has no value zone and no pivot zone.
