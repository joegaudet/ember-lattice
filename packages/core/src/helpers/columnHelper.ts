// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/helpers/columnHelper.ts @ 9.3.1.
import type { CellData, DeepKeys, DeepValue, RowData } from '../types/type-utils.ts'
import type { TableFeatures } from '../types/TableFeatures.ts'
import type {
  AccessorFn,
  AccessorFnColumnDef,
  AccessorKeyColumnDef,
  ColumnDef,
  DisplayColumnDef,
  GroupColumnDef,
  IdentifiedColumnDef,
} from '../types/ColumnDef.ts'

type AccessorValue<TData extends RowData, TAccessor> =
  TAccessor extends AccessorFn<TData, infer TReturn>
    ? TReturn
    : TAccessor extends DeepKeys<TData>
      ? DeepValue<TData, TAccessor>
      : never

// One column def for each value type, so each def is checked against its own value type. A
// constraint of `ColumnDef<…, unknown>` makes TypeScript compare `ColumnDef<…, V>` with
// `ColumnDef<…, unknown>`. That result depends on the order in which TypeScript measures the
// variance of the `ColumnDef`, `Column` and `HeaderContext` cycle, and can be wrong in an app.
type ColumnDefsOf<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValues extends ReadonlyArray<CellData>,
> = { [K in keyof TValues]: ColumnDef<TFeatures, TData, TValues[K]> }

type AccessorInput<TFeatures extends TableFeatures, TData extends RowData, TAccessor, TValue> =
  TAccessor extends AccessorFn<TData>
    ? DisplayColumnDef<TFeatures, TData, TValue>
    : IdentifiedColumnDef<TFeatures, TData, TValue>

type AccessorOutput<TFeatures extends TableFeatures, TData extends RowData, TAccessor, TValue> =
  TAccessor extends AccessorFn<TData>
    ? AccessorFnColumnDef<TFeatures, TData, TValue>
    : AccessorKeyColumnDef<TFeatures, TData, TValue>

export interface ColumnHelper<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
> {
  /**
   * Creates a data column definition with an accessor key or function to extract the cell value.
   * @example
   * ```ts
   * helper.accessor('firstName', { cell: (info) => info.getValue() })
   * helper.accessor((row) => row.lastName, { id: 'lastName' })
   * ```
   */
  accessor: <
    TAccessor extends AccessorFn<TData> | DeepKeys<TData>,
    TValue extends AccessorValue<TData, TAccessor>,
  >(
    accessor: TAccessor,
    column: AccessorInput<TFeatures, TData, TAccessor, TValue>,
  ) => AccessorOutput<TFeatures, TData, TAccessor, TValue>
  /**
   * Wraps an array of column definitions to preserve each column's individual TValue type.
   * Uses variadic tuple types to infer element types before checking constraints, preventing type widening.
   * @example
   * ```ts
   * helper.columns([helper.accessor('firstName', {}), helper.accessor('age', {})])
   * ```
   */
  columns: <TValues extends ReadonlyArray<CellData>>(
    columns: [...ColumnDefsOf<TFeatures, TData, TValues>],
  ) => Array<ColumnDef<TFeatures, TData, unknown>> & [...ColumnDefsOf<TFeatures, TData, TValues>]
  /**
   * Creates a display column definition for non-data columns like actions or row selection.
   * @example
   * ```ts
   * helper.display({ id: 'actions', header: 'Actions', cell: () => <button>Edit</button> })
   * ```
   */
  display: (
    column: DisplayColumnDef<TFeatures, TData>,
  ) => DisplayColumnDef<TFeatures, TData, unknown>
  /**
   * Creates a group column definition that contains nested child columns.
   * @example
   * ```ts
   * helper.group({
   *   id: 'name',
   *   header: 'Name',
   *   columns: helper.columns([
   *     helper.accessor('firstName', {}),
   *     helper.accessor('lastName', { id: 'lastName' }),
   *   ]),
   * })
   * ```
   */
  group: (
    column: GroupColumnDef<TFeatures, TData, unknown>,
  ) => GroupColumnDef<TFeatures, TData, unknown>
}

/**
 * Creates helper functions for authoring column definitions with stronger value
 * inference.
 *
 * `accessor` infers `TValue` from an accessor key or accessor function,
 * `display` creates non-data columns, `group` creates parent columns, and
 * `columns` preserves tuple-level value types for arrays. At runtime these
 * helpers only return column definition objects.
 *
 * @example
 * ```tsx
 * const helper = createColumnHelper<typeof features, Person>() // features is the result of `tableFeatures({})` helper
 * const columns = [
 *  helper.display({ id: 'actions', header: 'Actions' }),
 *  helper.accessor('firstName', {}),
 *  helper.accessor((row) => row.lastName, { id: 'lastName' }),
 * ]
 * ```
 */
export function createColumnHelper<
  TFeatures extends TableFeatures,
  TData extends RowData,
>(): ColumnHelper<TFeatures, TData> {
  return {
    accessor: <
      TAccessor extends AccessorFn<TData> | DeepKeys<TData>,
      TValue extends AccessorValue<TData, TAccessor>,
    >(
      accessor: TAccessor,
      column: AccessorInput<TFeatures, TData, TAccessor, TValue>,
    ) => {
      // TypeScript cannot narrow the conditional return type from the `typeof` check.
      return (
        typeof accessor === 'function'
          ? {
              ...column,
              accessorFn: accessor,
            }
          : {
              ...column,
              accessorKey: accessor,
            }
      ) as AccessorOutput<TFeatures, TData, TAccessor, TValue>
    },
    columns: <TValues extends ReadonlyArray<CellData>>(
      columns: [...ColumnDefsOf<TFeatures, TData, TValues>],
    ): Array<ColumnDef<TFeatures, TData, unknown>> & [...ColumnDefsOf<TFeatures, TData, TValues>] =>
      // The cast forgets each column's own value type, as the table reads every column as `unknown`.
      columns as Array<ColumnDef<TFeatures, TData, unknown>> &
        [...ColumnDefsOf<TFeatures, TData, TValues>],
    display: column => column,
    group: column => column,
  }
}
