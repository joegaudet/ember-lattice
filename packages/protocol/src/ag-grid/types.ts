/**
 * AG Grid server-side row model shapes, copied (JSON parts only) from the AG Grid source:
 *
 *   repo     https://github.com/ag-grid/ag-grid
 *   branch   latest, at commit a87e7f20590bad427b8f2af85a0a9e925baa1f0d (2026-12-01)
 *   package  ag-grid-community 36.3.0-beta.20261201.1142 (latest release tag: release-36.3.0)
 *
 * Files, under packages/ag-grid-community/src/ at that commit:
 *   interfaces/iServerSideDatasource.ts   IServerSideGetRowsRequest
 *   interfaces/iServerSideRowModel.ts     LoadSuccessParams
 *   interfaces/iColumnVO.ts               ColumnVO
 *   interfaces/iSortModelItem.ts          SortModelItem
 *   interfaces/iSort.ts                   SortDirection, SortType
 *   interfaces/iFilter.ts                 FilterModel
 *   interfaces/iSetFilter.ts              SetFilterModel, SetFilterModelValue
 *   interfaces/iMultiFilter.ts            IMultiFilterModel
 *   interfaces/advancedFilterModel.ts     AdvancedFilterModel and its members
 *   filter/provided/iProvidedFilter.ts    ProvidedFilterModel
 *   filter/provided/iSimpleFilter.ts      ISimpleFilterModel, ICombinedSimpleModel, option keys
 *   filter/provided/text/iTextFilter.ts   TextFilterModel
 *   filter/provided/number/iNumberFilter.ts NumberFilterModel
 *   filter/provided/date/iDateFilter.ts   DateFilterModel
 *   filter/provided/bigInt/iBigIntFilter.ts BigIntFilterModel
 *   filter/provided/iScalarFilter.ts      inRangeInclusive (default false: exclusive)
 *
 * Lattice does not depend on AG Grid. These types are a copy so the translator can type its input.
 */

export interface ColumnVO {
  id: string
  displayName: string
  field?: string
  aggFunc?: string
}

export interface SortModelItem {
  colId: string
  sort: 'asc' | 'desc'
  type?: 'absolute' | 'default'
}

export interface FilterModel {
  [colId: string]: unknown
}

export interface IServerSideGetRowsRequest {
  startRow: number | undefined
  endRow: number | undefined
  rowGroupCols: ColumnVO[]
  valueCols: ColumnVO[]
  pivotCols: ColumnVO[]
  pivotMode: boolean
  groupKeys: string[]
  filterModel: FilterModel | AdvancedFilterModel | null
  sortModel: SortModelItem[]
}

export interface LoadSuccessParams<TData = unknown> {
  rowData: TData[]
  rowCount?: number
  groupLevelInfo?: unknown
  pivotResultFields?: string[]
  grandTotalData?: Partial<TData> | null
}

export type ISimpleFilterModelPresetType =
  | 'today'
  | 'yesterday'
  | 'tomorrow'
  | 'thisWeek'
  | 'lastWeek'
  | 'nextWeek'
  | 'thisMonth'
  | 'lastMonth'
  | 'nextMonth'
  | 'thisQuarter'
  | 'lastQuarter'
  | 'nextQuarter'
  | 'thisYear'
  | 'lastYear'
  | 'nextYear'
  | 'yearToDate'
  | 'last7Days'
  | 'last30Days'
  | 'last90Days'
  | 'last6Months'
  | 'last12Months'
  | 'last24Months'

export type TextFilterOptionKey =
  | 'empty'
  | 'blank'
  | 'notBlank'
  | 'equals'
  | 'notEqual'
  | 'contains'
  | 'notContains'
  | 'startsWith'
  | 'endsWith'
export type ScalarFilterOptionKey =
  | 'empty'
  | 'blank'
  | 'notBlank'
  | 'equals'
  | 'notEqual'
  | 'lessThan'
  | 'lessThanOrEqual'
  | 'greaterThan'
  | 'greaterThanOrEqual'
  | 'inRange'

export interface TextFilterModel {
  filterType?: 'text'
  type?: TextFilterOptionKey | string | null
  filter?: string | null
  filterTo?: string | null
}
export interface NumberFilterModel {
  filterType?: 'number'
  type?: ScalarFilterOptionKey | string | null
  filter?: number | null
  filterTo?: number | null
}
export interface BigIntFilterModel {
  filterType?: 'bigint'
  type?: ScalarFilterOptionKey | string | null
  filter?: string | null
  filterTo?: string | null
}
/** `dateFrom` and `dateTo` are `YYYY-MM-DD hh:mm:ss`, `YYYY-MM-DDThh:mm:ss` or `YYYY-MM-DD`. */
export interface DateFilterModel {
  filterType?: 'date'
  type?: ScalarFilterOptionKey | ISimpleFilterModelPresetType | string | null
  dateFrom: string | null | undefined
  dateTo: string | null | undefined
}
export type ISimpleFilterModel =
  TextFilterModel | NumberFilterModel | BigIntFilterModel | DateFilterModel

/** A column filter with two or more conditions. AG Grid finds it by `operator`. */
export interface ICombinedSimpleModel<M extends ISimpleFilterModel = ISimpleFilterModel> {
  filterType?: string
  operator: 'AND' | 'OR'
  conditions: M[]
}

export type SetFilterModelValue = (string | null)[]
export interface SetFilterModel {
  filterType?: 'set'
  values: SetFilterModelValue
}

/** Child models are in `filterParams` order. A child is null when that filter is not active. */
export interface IMultiFilterModel {
  filterType?: 'multi'
  filterModels: unknown[] | null
}

export type AdvancedFilterModel = JoinAdvancedFilterModel | ColumnAdvancedFilterModel

export interface JoinAdvancedFilterModel {
  filterType: 'join'
  type: 'AND' | 'OR'
  conditions: AdvancedFilterModel[]
}

export type TextAdvancedFilterModelType =
  | 'equals'
  | 'notEqual'
  | 'contains'
  | 'notContains'
  | 'startsWith'
  | 'endsWith'
  | 'blank'
  | 'notBlank'
export type ScalarAdvancedFilterModelType =
  | 'equals'
  | 'notEqual'
  | 'lessThan'
  | 'lessThanOrEqual'
  | 'greaterThan'
  | 'greaterThanOrEqual'
  | 'inRange'
  | 'blank'
  | 'notBlank'

interface ColumnAdvancedBase<F extends string, T, V> {
  filterType: F
  colId: string
  type: T
  filter?: V
  filterTo?: V
}

export type ColumnAdvancedFilterModel =
  | ColumnAdvancedBase<'text' | 'object', TextAdvancedFilterModelType | string, string>
  | ColumnAdvancedBase<'number', ScalarAdvancedFilterModelType | string, number>
  | ColumnAdvancedBase<'bigint', ScalarAdvancedFilterModelType | string, string>
  | ColumnAdvancedBase<
      'date' | 'dateString' | 'dateTime' | 'dateTimeString',
      ScalarAdvancedFilterModelType | ISimpleFilterModelPresetType | string,
      string
    >
  | ColumnAdvancedBase<'boolean', 'true' | 'false' | 'blank' | 'notBlank' | string, string>
  | { filterType: 'set'; colId: string; type: 'isAnyOf' | 'isNoneOf'; values: SetFilterModelValue }
