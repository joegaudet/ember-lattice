// A type fixture: it augments the global fn registries the way the README shows.
// Only `tests/tsconfig.typecheck.json` includes this file. The augmentation is global to
// that program, so the `src` types must also typecheck with non-empty registries.
import type {
  AggregationFnDef,
  ColumnDef,
  FilterFn,
  RowData,
  SortFn,
  TableFeatures,
} from '../../src/index.ts'

declare module '../../src/index.ts' {
  interface FilterFns {
    fuzzy: FilterFn<TableFeatures, RowData>
  }

  interface SortFns {
    byLength: SortFn<TableFeatures, RowData>
  }

  interface AggregationFns {
    median: AggregationFnDef<TableFeatures, RowData, unknown, unknown>
  }
}

interface Person {
  name: string
}

export const augmentedColumn: ColumnDef<TableFeatures, Person> = {
  accessorKey: 'name',
  filterFn: 'fuzzy',
  sortFn: 'byLength',
  aggregationFn: 'median',
}
