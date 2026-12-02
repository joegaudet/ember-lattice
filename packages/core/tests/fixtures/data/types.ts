// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/tests/fixtures/data/types.ts @ 9.3.1.
import type { ColumnDef, RowData, TableFeatures } from '../../../src/index.ts'

export type PersonKeys = keyof Person
export type PersonColumn<
  TFeatures extends TableFeatures,
  TData extends RowData = Person,
> = ColumnDef<TFeatures, TData>

export type Person = {
  id: string
  firstName: string
  lastName: string
  age: number
  visits: number
  progress: number
  status: 'relationship' | 'complicated' | 'single'
  subRows?: Array<Person>
}
