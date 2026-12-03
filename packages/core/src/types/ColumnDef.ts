// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/ColumnDef.ts @ 9.3.1.
import type { CellData, RowData, UnionToIntersection } from './type-utils.ts'
import type { ExtractFeatureMapTypes, IsAny, TableFeatures } from './TableFeatures.ts'
import type { CellContext } from '../core/cells/coreCellsFeature.types.ts'
import type { HeaderContext } from '../core/headers/coreHeadersFeature.types.ts'
import type { ColumnDef_ColumnFiltering } from '../features/column-filtering/columnFilteringFeature.types.ts'
import type { ColumnDef_CalculatedColumns } from '../features/calculated-columns/calculatedColumnsFeature.ts'
import type { ColumnDef_RowAggregation } from '../features/row-aggregation/rowAggregationFeature.types.ts'
import type { ColumnDef_CellSelection } from '../features/cell-selection/cellSelectionFeature.types.ts'
import type { ColumnDef_CellSpanning } from '../features/cell-spanning/cellSpanningFeature.types.ts'
import type { ColumnDef_ColumnGrouping } from '../features/column-grouping/columnGroupingFeature.types.ts'
import type { ColumnDef_ColumnPinning } from '../features/column-pinning/columnPinningFeature.types.ts'
import type { ColumnDef_ColumnResizing } from '../features/column-resizing/columnResizingFeature.types.ts'
import type { ColumnDef_ColumnSizing } from '../features/column-sizing/columnSizingFeature.types.ts'
import type { ColumnDef_ColumnVisibility } from '../features/column-visibility/columnVisibilityFeature.types.ts'
import type { ColumnDef_GlobalFiltering } from '../features/global-filtering/globalFilteringFeature.types.ts'
import type { ColumnDef_RowSorting } from '../features/row-sorting/rowSortingFeature.types.ts'

// The `_` type parameters are not used here. A `declare module` augmentation must use the same names.
export interface ColumnMeta<
  in out _TFeatures extends TableFeatures,
  in out _TData extends RowData,
  _TValue extends CellData = CellData,
> {}

/**
 * Resolves the type of `columnDef.meta` for a feature set.
 *
 * When the features object declares a `columnMeta` type-only slot
 * (`tableFeatures({ ..., columnMeta: {} as MyColumnMeta })`), that type wins.
 * Otherwise this falls back to the global declaration-merged `ColumnMeta`
 * interface.
 */
export type ExtractColumnMeta<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> =
  IsAny<TFeatures> extends true
    ? ColumnMeta<TFeatures, TData, TValue>
    : TFeatures extends { columnMeta: infer TMeta extends object }
      ? TMeta
      : ColumnMeta<TFeatures, TData, TValue>

/**
 * Reads a cell value from an original row object.
 *
 * The row index is provided for accessors that need stable position-aware
 * derived values.
 */
export type AccessorFn<TData extends RowData, TValue extends CellData = CellData> = (
  originalRow: TData,
  index: number,
) => TValue

/**
 * A renderable column template value.
 *
 * Strings render directly; functions receive the relevant cell/header context
 * and can return framework-specific render output.
 */
export type ColumnDefTemplate<TProps extends object> =
  | string
  // Method syntax makes `props` bivariant, so a def with a narrow `TValue` fits a list of defs.
  | { bivarianceHack(props: TProps): unknown }['bivarianceHack']

/**
 * The `TValue` of a def in the table `columns` option. TanStack uses `any` there.
 *
 * Through the built declarations, TypeScript measures `TValue` of `Column` and `HeaderContext`
 * as invariant, so `ColumnDef<…, string>` does not fit `ColumnDef<…, unknown>`. With
 * `AnyValue`, each member that uses the value type gets a supertype for all value types (see
 * `ValueMember`). Thus a def of each value type fits, also in a mixed list without the helper.
 */
export interface AnyValue {
  readonly '~latticeAnyValue': true
}

/**
 * Selects the type of a def member that uses `TValue`: `TErased` for `AnyValue`, else
 * `TMember`. `TErased` is the member for `unknown`; a callback also accepts
 * `CallableFunction`. Each function fits `CallableFunction`, and it has no call signature, so
 * an inline callback keeps its contextual type. `any` also selects `TErased`.
 */
export type ValueMember<TValue, TMember, TErased> = [TValue] extends [AnyValue] ? TErased : TMember

export type StringOrTemplateHeader<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = ValueMember<
  TValue,
  string | ColumnDefTemplate<HeaderContext<TFeatures, TData, TValue>>,
  string | ColumnDefTemplate<HeaderContext<TFeatures, TData, unknown>> | CallableFunction
>

export interface StringHeaderIdentifier {
  /**
   * Header text used both for rendering and as a fallback column id.
   */
  header: string
  /**
   * Optional explicit id that overrides the header-derived id.
   */
  id?: string
}

export interface IdIdentifier<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
  TValue extends CellData = CellData,
> {
  /**
   * Explicit stable column id.
   */
  id: string
  /**
   * Header text or template used to render this column's header.
   */
  header?: StringOrTemplateHeader<TFeatures, TData, TValue>
}
type ColumnIdentifiers<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = IdIdentifier<TFeatures, TData, TValue> | StringHeaderIdentifier

interface ColumnDefBase_Core<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> {
  /**
   * Produces the values used by faceting/grouping for this column.
   *
   * When omitted, the normal accessor value is wrapped in a single-item array.
   */
  getUniqueValues?: AccessorFn<TData, ReadonlyArray<unknown>>
  /**
   * Footer template rendered with header context.
   */
  footer?: ValueMember<
    TValue,
    ColumnDefTemplate<HeaderContext<TFeatures, TData, TValue>>,
    ColumnDefTemplate<HeaderContext<TFeatures, TData, unknown>> | CallableFunction
  >
  /**
   * Cell template rendered with cell context.
   */
  cell?: ValueMember<
    TValue,
    ColumnDefTemplate<CellContext<TFeatures, TData, TValue>>,
    ColumnDefTemplate<CellContext<TFeatures, TData, unknown>> | CallableFunction
  >
  /**
   * User-defined metadata available on the resolved column definition.
   *
   * Declare its type per-table via the `columnMeta` type-only slot on the
   * `features` option, or globally via declaration merging on `ColumnMeta`.
   */
  meta?: ValueMember<
    TValue,
    ExtractColumnMeta<TFeatures, TData, TValue>,
    ExtractColumnMeta<TFeatures, TData, unknown>
  >
}

export interface ColumnDef_FeatureMap<
  in out TFeatures extends TableFeatures,
  in out TData extends RowData,
  TValue extends CellData,
> {
  calculatedColumnsFeature: ColumnDef_CalculatedColumns
  cellSelectionFeature: ColumnDef_CellSelection
  cellSpanningFeature: ColumnDef_CellSpanning<TFeatures, TData, TValue>
  columnFilteringFeature: ColumnDef_ColumnFiltering<TFeatures, TData>
  columnGroupingFeature: ColumnDef_ColumnGrouping<TFeatures, TData>
  columnPinningFeature: ColumnDef_ColumnPinning
  columnResizingFeature: ColumnDef_ColumnResizing
  columnSizingFeature: ColumnDef_ColumnSizing
  columnVisibilityFeature: ColumnDef_ColumnVisibility
  globalFilteringFeature: ColumnDef_GlobalFiltering
  rowAggregationFeature: ColumnDef_RowAggregation<TFeatures, TData, TValue>
  rowSortingFeature: ColumnDef_RowSorting<TFeatures, TData>
}

export type ColumnDefBase<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = ColumnDefBase_Core<TFeatures, TData, TValue> &
  ExtractFeatureMapTypes<TFeatures, ColumnDef_FeatureMap<TFeatures, TData, TValue>>

export type ColumnDefBase_All<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = ColumnDefBase_Core<TFeatures, TData, TValue> &
  Partial<
    ColumnDef_RowAggregation<TFeatures, TData, TValue> &
      ColumnDef_CellSelection &
      ColumnDef_CellSpanning<TFeatures, TData, TValue> &
      ColumnDef_ColumnVisibility &
      ColumnDef_ColumnPinning &
      ColumnDef_ColumnFiltering<TFeatures, TData> &
      ColumnDef_GlobalFiltering &
      ColumnDef_RowSorting<TFeatures, TData> &
      ColumnDef_ColumnGrouping<TFeatures, TData> &
      ColumnDef_ColumnSizing &
      ColumnDef_ColumnResizing &
      ColumnDef_CalculatedColumns
  >

export type IdentifiedColumnDef<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = ColumnDefBase<TFeatures, TData, TValue> & {
  id?: string
  header?: StringOrTemplateHeader<TFeatures, TData, TValue>
}

export type DisplayColumnDef<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = ColumnDefBase<TFeatures, TData, TValue> & ColumnIdentifiers<TFeatures, TData, TValue>
type GroupColumnDefBase<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = ColumnDefBase<TFeatures, TData, TValue> & {
  columns?: ReadonlyArray<ColumnDef<TFeatures, TData, AnyValue>>
}

export type GroupColumnDef<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = GroupColumnDefBase<TFeatures, TData, TValue> & ColumnIdentifiers<TFeatures, TData, TValue>

export type AccessorFnColumnDefBase<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = ColumnDefBase<TFeatures, TData, TValue> & {
  accessorFn: ValueMember<TValue, AccessorFn<TData, TValue>, AccessorFn<TData, unknown>>
}

export type AccessorFnColumnDef<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = AccessorFnColumnDefBase<TFeatures, TData, TValue> & ColumnIdentifiers<TFeatures, TData, TValue>

export type AccessorKeyColumnDefBase<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = ColumnDefBase<TFeatures, TData, TValue> & {
  id?: string
  accessorKey: (string & Record<never, never>) | keyof TData
}

export type AccessorKeyColumnDef<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = AccessorKeyColumnDefBase<TFeatures, TData, TValue> &
  Partial<ColumnIdentifiers<TFeatures, TData, TValue>>

export type AccessorColumnDef<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = AccessorKeyColumnDef<TFeatures, TData, TValue> | AccessorFnColumnDef<TFeatures, TData, TValue>

export type ColumnDef<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> =
  | DisplayColumnDef<TFeatures, TData, TValue>
  | GroupColumnDef<TFeatures, TData, TValue>
  | AccessorColumnDef<TFeatures, TData, TValue>

export type ColumnDefResolved<
  TFeatures extends TableFeatures,
  TData extends RowData,
  TValue extends CellData = CellData,
> = Partial<UnionToIntersection<ColumnDef<TFeatures, TData, TValue>>> & {
  accessorKey?: (string & Record<never, never>) | keyof TData
}
