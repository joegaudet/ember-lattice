// Lattice: BigInt sort and filter functions (ADR 0019). Not ported.
import { constructFilterFn } from '../features/column-filtering/filterFns.ts'
import { constructSortFn } from '../features/row-sorting/sortFns.ts'

/**
 * Converts a value to a `bigint`. A `bigint`, an integer number and an integer string convert.
 * All other values give `undefined`.
 */
export function toBigInt(value: unknown): bigint | undefined {
  if (typeof value === 'bigint') return value
  if (typeof value === 'number') return Number.isInteger(value) ? BigInt(value) : undefined
  if (typeof value === 'string' && /^\s*[-+]?\d+\s*$/.test(value)) return BigInt(value.trim())
  return undefined
}

/** Compares two `bigint` values. `undefined` goes after all values. */
export function compareBigInt(a: bigint | undefined, b: bigint | undefined): number {
  if (a === undefined || b === undefined) return a === b ? 0 : a === undefined ? 1 : -1
  return a < b ? -1 : a > b ? 1 : 0
}

/** Sorts `bigint` values exactly, also past `Number.MAX_SAFE_INTEGER`. */
export const sortFn_bigint = /* @__PURE__ */ constructSortFn({
  resolveDataValue: toBigInt,
  sort: (a: bigint | undefined, b: bigint | undefined) => compareBigInt(a, b),
})

const blank = (v: unknown) => v === undefined || v === null || v === ''

function scalarFilter(test: (data: bigint, filter: bigint) => boolean) {
  return constructFilterFn({
    filter: (data: bigint | undefined, filter: bigint | undefined) =>
      data !== undefined && filter !== undefined && test(data, filter),
    resolveDataValue: toBigInt,
    resolveFilterValue: toBigInt,
    autoRemove: blank,
  })
}

/** Keeps rows whose `bigint` value equals the filter value. */
export const filterFn_bigintEquals = /* @__PURE__ */ scalarFilter((a, b) => a === b)
/** Keeps rows whose `bigint` value is more than the filter value. */
export const filterFn_bigintGreaterThan = /* @__PURE__ */ scalarFilter((a, b) => a > b)
/** Keeps rows whose `bigint` value is more than or equal to the filter value. */
export const filterFn_bigintGreaterThanOrEqualTo = /* @__PURE__ */ scalarFilter((a, b) => a >= b)
/** Keeps rows whose `bigint` value is less than the filter value. */
export const filterFn_bigintLessThan = /* @__PURE__ */ scalarFilter((a, b) => a < b)
/** Keeps rows whose `bigint` value is less than or equal to the filter value. */
export const filterFn_bigintLessThanOrEqualTo = /* @__PURE__ */ scalarFilter((a, b) => a <= b)

/**
 * Keeps rows whose `bigint` value is in an inclusive `[min, max]` range. A blank or bad end is
 * open. The filter swaps reversed ends.
 */
export const filterFn_bigintInRange = /* @__PURE__ */ constructFilterFn({
  filter: (data: bigint | undefined, range: [bigint | undefined, bigint | undefined]) => {
    if (data === undefined) return false
    const [min, max] = range
    return (min === undefined || data >= min) && (max === undefined || data <= max)
  },
  resolveDataValue: toBigInt,
  resolveFilterValue: (value: [unknown, unknown]) => {
    const min = toBigInt(value[0])
    const max = toBigInt(value[1])
    return min !== undefined && max !== undefined && min > max ? [max, min] : [min, max]
  },
  autoRemove: (v: unknown) => blank(v) || (Array.isArray(v) && blank(v[0]) && blank(v[1])),
})
