// Auto-generated columns (contract section 11): one column def for each key of the first rows.
import is from '@sindresorhus/is'
import type { GridColumnType } from './types.ts'

/** A column def that `autoColumns` makes. */
export interface AutoColumnDef {
  id: string
  accessorKey: string
  header: string
  meta?: { columnType: GridColumnType }
}

export interface AutoColumnsOptions {
  /** The number of rows to read the keys from. Default: 10. */
  sample?: number
  /** Column types, the first one first: a key gets the first type whose `isValue` takes its value. */
  types?: ReadonlyArray<GridColumnType>
}

/** `owner_name` and `ownerName` give `Owner name`. */
const headerOf = (key: string) => {
  const words = key
    .replace(/([a-z0-9])([A-Z])/g, '$1 $2')
    .replace(/[_-]+/g, ' ')
    .trim()
    .toLowerCase()
  return words.charAt(0).toUpperCase() + words.slice(1)
}

/**
 * Column defs from the keys of the first rows, in the order the keys come. The type of a key is
 * from its first value that is not null or undefined.
 */
export function autoColumns(
  rows: ReadonlyArray<unknown>,
  options: AutoColumnsOptions = {},
): AutoColumnDef[] {
  const first = new Map<string, unknown>()
  for (const row of rows.slice(0, options.sample ?? 10)) {
    if (!is.plainObject(row)) continue
    for (const [key, value] of Object.entries(row)) {
      if (!first.has(key) || is.nullOrUndefined(first.get(key))) first.set(key, value)
    }
  }
  return [...first].map(([key, value]) => {
    const type = is.nullOrUndefined(value)
      ? undefined
      : options.types?.find(t => t.isValue?.(value) ?? false)
    return {
      id: key,
      accessorKey: key,
      header: headerOf(key),
      ...(type && { meta: { columnType: type } }),
    }
  })
}
