// A type test as an app sees the package: it imports `@ember-lattice/core`, which resolves to
// the built declarations. TypeScript measures the variance of `TValue` there in a different
// order than in `src`, so a test that imports `src` cannot show this failure.
// The shapes copy the Joinery data table examples (a display column, a string column and a
// number column whose `cell` reads `getValue<number>()`). This file only gets a typecheck.
import type { ColumnDef, ColumnHelper, TableFeature, TableOptions } from '@ember-lattice/core'

type NoFeatures = Record<never, never>

interface Payment {
  id: string
  amount: number
  status: string
}

// Put the helper calls first: the failure depends on which comparison TypeScript does first.
declare const plainHelper: ColumnHelper<NoFeatures, Payment>

export const plainColumns = plainHelper.columns([
  plainHelper.accessor('status', { header: 'Status' }),
  plainHelper.accessor('amount', {
    header: 'Amount',
    cell: info => info.getValue<number>().toFixed(2),
  }),
])

export const plainOptions: Pick<TableOptions<NoFeatures, Payment>, 'columns'> = {
  columns: plainColumns,
}

interface DataTableFeatures {
  columnFilteringFeature: TableFeature
  columnVisibilityFeature: TableFeature
  rowPaginationFeature: TableFeature
  rowSelectionFeature: TableFeature
  rowSortingFeature: TableFeature
}

declare const helper: ColumnHelper<DataTableFeatures, Payment>

export const columns = helper.columns([
  helper.display({ id: 'select', enableSorting: false, enableHiding: false }),
  helper.accessor('status', { header: 'Status' }),
  helper.accessor('amount', {
    header: 'Amount',
    cell: info => info.getValue<number>().toFixed(2),
  }),
])

export const options: Pick<TableOptions<DataTableFeatures, Payment>, 'columns'> = { columns }

// A raw list of defs with different value types, built without the helper. TanStack accepts
// this list because its `columns` option uses `any`.
interface Person {
  name: string
  age: number
}

interface AllValueFeatures extends DataTableFeatures {
  cellSpanningFeature: TableFeature
  rowAggregationFeature: TableFeature
}

declare const nameColumn: ColumnDef<AllValueFeatures, Person, string>
declare const ageColumn: ColumnDef<AllValueFeatures, Person, number>

export const rawOptions: Pick<TableOptions<AllValueFeatures, Person>, 'columns'> = {
  columns: [nameColumn, ageColumn],
}

const nameDef: ColumnDef<DataTableFeatures, Person, string> = {
  accessorKey: 'name',
  cell: ctx => ctx.getValue<string>(),
}
const ageDef: ColumnDef<DataTableFeatures, Person, number> = {
  accessorFn: row => row.age,
  id: 'age',
  cell: ctx => ctx.getValue<number>().toFixed(0),
}

export const rawLiteralOptions: Pick<TableOptions<DataTableFeatures, Person>, 'columns'> = {
  columns: [nameDef, ageDef],
}

// The same defs inline: each callback keeps its contextual type.
export const rawInlineOptions: Pick<TableOptions<DataTableFeatures, Person>, 'columns'> = {
  columns: [
    { accessorKey: 'name', cell: ctx => ctx.getValue<string>() },
    { accessorKey: 'age', cell: ctx => ctx.getValue<number>().toFixed(0) },
  ],
}

// Group defs: a mixed list of children, nested two levels, typed and inline.
export const groupOptions: Pick<TableOptions<AllValueFeatures, Person>, 'columns'> = {
  columns: [
    {
      id: 'outer',
      header: 'Outer',
      columns: [
        { id: 'inner', header: 'Inner', columns: [nameColumn, ageColumn] },
        {
          id: 'inline',
          columns: [
            { accessorKey: 'name', cell: ctx => ctx.getValue<string>() },
            { accessorKey: 'age', cell: ctx => ctx.getValue<number>().toFixed(0) },
          ],
        },
      ],
    },
  ],
}
