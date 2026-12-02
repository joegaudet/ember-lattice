// The filter functions of the UI. Every filter UI writes a protocol `FilterNode` as the column
// filter value, so one filter function applies all of them, and a server gets the same tree.
// The row test is the protocol's own `matchesFilter`, so the client and a server keep the same rows.
import is from '@sindresorhus/is'
import { constructFilterFn } from '@ember-lattice/core'
import { matchesFilter } from '@ember-lattice/protocol'
import type { AllowList, ColumnType, FilterNode } from '@ember-lattice/protocol'
import { filterKind } from '../types.ts'
import type { FilterKind, UiColumn, UiTable } from '../types.ts'

/** The engine row and table, as the filter function sees them. */
interface FilterRow {
  getValue(columnId: string): unknown
  table?: { getColumn?(id: string): UiColumn | undefined }
}

interface Prepared {
  columns: string[]
  allowList: AllowList
}

const TYPES: Record<FilterKind, ColumnType> = {
  text: 'string',
  set: 'string',
  number: 'number',
  date: 'date',
}

function columnsOf(node: FilterNode, out: Set<string>): Set<string> {
  if (node.op === 'and' || node.op === 'or') node.nodes.forEach(n => columnsOf(n, out))
  else if (node.op === 'not') columnsOf(node.node, out)
  else out.add(node.column)
  return out
}

// The columns and the allow-list of a tree, made once for each filter value (the value object
// stays the same for all rows of one filter pass).
const prepared = new WeakMap<FilterNode, Prepared>()

function prepare(node: FilterNode, row: FilterRow): Prepared {
  let p = prepared.get(node)
  if (!p) {
    const columns = [...columnsOf(node, new Set())]
    const allowList = columns.map(name => {
      const column = row.table?.getColumn?.(name)
      return { name, type: column ? TYPES[filterKind(column)] : ('string' as const) }
    })
    p = { columns, allowList }
    prepared.set(node, p)
  }
  return p
}

/** A `Date` value is an ISO string in the protocol. */
const toProtocol = (v: unknown) => (is.date(v) ? v.toISOString() : v)

/** True when the tree keeps the engine row: the protocol's `matchesFilter`. */
export function rowMatches(node: FilterNode, row: FilterRow): boolean {
  const { columns, allowList } = prepare(node, row)
  const record: Record<string, unknown> = {}
  for (const c of columns) record[c] = toProtocol(row.getValue(c))
  return matchesFilter(node, record, allowList)
}

/**
 * The column filter function of every filter UI: the filter value is a `FilterNode`. Register it
 * as `node`: `tableFeatures({ ..., filterFns: latticeFilterFns })`, and give the column
 * `filterFn: 'node'`. An empty set filter (`in []`) stays a filter; only `undefined` removes it.
 */
export const filterFn_node = constructFilterFn({
  filter: (_value, filterValue, row) => rowMatches(filterValue as FilterNode, row),
  autoRemove: (value: unknown) => is.nullOrUndefined(value),
})

/** The filter functions to register in `tableFeatures({ filterFns })`. */
export const latticeFilterFns = { node: filterFn_node }

/** The global filter value: the quick filter text and the advanced filter tree. */
export interface GlobalFilterValue {
  quick?: string
  advanced?: FilterNode | null
}

const globalValue = (table: UiTable): GlobalFilterValue => {
  const value = table.atoms.globalFilter?.get()
  if (is.string(value)) return { quick: value }
  return is.plainObject(value) ? (value as GlobalFilterValue) : {}
}

/**
 * The global filter function: give it as the table option `globalFilterFn`. The engine calls it
 * for each column and keeps a row when one column passes. So a row passes when one column holds
 * the quick filter text and the advanced filter tree keeps the row.
 */
export const globalFilterFn = constructFilterFn({
  filter: (value, filterValue, row) => {
    const { quick, advanced } = filterValue as GlobalFilterValue
    if (advanced && !rowMatches(advanced, row)) return false
    return (
      !quick ||
      String(value ?? '')
        .toLowerCase()
        .includes(quick.toLowerCase())
    )
  },
})

function setGlobal(table: UiTable, next: GlobalFilterValue) {
  const empty = !next.quick && !next.advanced
  table.setGlobalFilter?.(empty ? undefined : next)
}

/** Sets the quick filter text. The advanced filter stays. */
export function setQuickFilter(table: UiTable, text: string) {
  setGlobal(table, { ...globalValue(table), quick: text })
}

/** Sets the advanced filter tree, or removes it with `null`. The quick filter stays. */
export function setAdvancedFilter(table: UiTable, node: FilterNode | null) {
  setGlobal(table, { ...globalValue(table), advanced: node })
}

/** The quick filter text of the table. */
export const quickFilterText = (table: UiTable): string => globalValue(table).quick ?? ''

/** The advanced filter tree of the table. */
export const advancedFilter = (table: UiTable): FilterNode | null =>
  globalValue(table).advanced ?? null
