// Lattice: the group filter (ADR 0019). Not ported.
import { constructFilterFn } from '../features/column-filtering/filterFns.ts'

/**
 * Keeps the rows in the chosen groups. The filter value is a list of group key paths, in the
 * order of the `grouping` state: `[['US'], ['CA', 'Toronto']]` keeps all of US and only Toronto
 * in CA. A row passes when one path is a start of the row's own key path. Put it on any column;
 * it reads the grouping columns. An empty list removes the filter.
 */
export const filterFn_groupKeys = /* @__PURE__ */ constructFilterFn({
  filter: (_dataValue: unknown, paths: ReadonlyArray<ReadonlyArray<unknown>>, row) => {
    const grouping = row.table.atoms.grouping?.get() ?? []
    return paths.some(path =>
      path.every((key, i) => i < grouping.length && row.getValue(grouping[i]!) === key),
    )
  },
  autoRemove: (value: unknown) => !Array.isArray(value) || value.length === 0,
})
