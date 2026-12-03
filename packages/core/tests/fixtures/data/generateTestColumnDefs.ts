// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/tests/fixtures/data/generateTestColumnDefs.ts @ 9.3.1.
import { createColumnHelper } from '../../../src/index.ts'
import type { Person, PersonColumn, PersonKeys } from './types.ts'
import type { RowData, TableFeatures } from '../../../src/index.ts'

export function generateTestColumnDefs<
  TFeatures extends TableFeatures,
  TData extends RowData = Person,
>(people: Array<TData>): Array<PersonColumn<TFeatures, TData>> {
  const columnHelper = createColumnHelper<TFeatures, TData>()
  const person = people[0]

  if (!person) {
    return []
  }

  // The keys come from a sample row at runtime, so the compiler cannot relate them to `TData`.
  // This view of the helper takes the key and the column def as they are.
  const accessor = columnHelper.accessor as unknown as (
    key: PersonKeys,
    column: { id: PersonKeys },
  ) => PersonColumn<TFeatures, TData>

  return Object.keys(person).map(key => {
    const typedKey = key as PersonKeys

    return accessor(typedKey, { id: typedKey })
  })
}
