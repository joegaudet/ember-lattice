# @ember-lattice/core

The Lattice engine: columns, rows, state atoms, features and the row model pipeline, in Ember-native code.

Part of [Lattice](https://joegaudet.com/ember-lattice/). Not released yet.

## How to extend ColumnMeta / TableMeta / FilterFns / SortFns / AggregationFns / FilterMeta

These interfaces are empty in Lattice. Add your own keys with a `declare module` augmentation.

TypeScript merges two declarations of an interface only when the type parameters have the same names. `ColumnMeta` and `TableMeta` use type parameter names that start with `_`. Use the same names in your augmentation:

```ts
import '@ember-lattice/core'
import type { CellData, RowData, TableFeatures } from '@ember-lattice/core'

declare module '@ember-lattice/core' {
  interface ColumnMeta<
    _TFeatures extends TableFeatures,
    _TData extends RowData,
    _TValue extends CellData = CellData,
  > {
    align?: 'start' | 'end'
  }

  interface TableMeta<_TFeatures extends TableFeatures, _TData extends RowData> {
    updateData: (rowIndex: number, columnId: string, value: unknown) => void
  }
}
```

`FilterFns`, `SortFns`, `AggregationFns` and `FilterMeta` have no type parameters:

```ts
import '@ember-lattice/core'
import type {
  AggregationFnDef,
  FilterFn,
  RowData,
  SortFn,
  TableFeatures,
} from '@ember-lattice/core'

declare module '@ember-lattice/core' {
  interface FilterFns {
    fuzzy: FilterFn<TableFeatures, RowData>
  }

  interface SortFns {
    byLength: SortFn<TableFeatures, RowData>
  }

  interface AggregationFns {
    median: AggregationFnDef<TableFeatures, RowData, unknown, unknown>
  }

  interface FilterMeta {
    itemRank: number
  }
}
```

A feature set can also declare these types in a type-only slot, for example `tableFeatures({ ..., columnMeta: {} as MyColumnMeta })`. The slot wins over the global interface.
