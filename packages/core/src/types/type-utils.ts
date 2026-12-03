// Ported from TanStack Table (MIT, Copyright (c) 2016 Tanner Linsley), packages/table-core/src/types/type-utils.ts @ 9.3.1.
export type Updater<T> = T | ((old: T) => T)

export type OnChangeFn<T> = (updaterOrValue: Updater<T>) => void

export type RowData = object

export type CellData = unknown

/**
 * Normalizes a row's value before a filter or sort comparator sees it.
 *
 * Attach as `resolveDataValue` on filter/sort functions built with
 * `constructFilterFn`/`constructSortFn` (e.g. to lowercase or strip diacritics).
 * `TResolved` is the type of the value that the function returns.
 */
export type TransformDataValueFn<TResolved = unknown> = (dataValue: unknown) => TResolved

export type PartialKeys<T, K extends keyof T> = Omit<T, K> & Partial<Pick<T, K>>

export type RequiredKeys<T, K extends keyof T> = Omit<T, K> & Required<Pick<T, K>>

export type UnionToIntersection<T> = (T extends unknown ? (x: T) => unknown : never) extends (
  x: infer R,
) => unknown
  ? R
  : never

type ComputeRange<N extends number, Result extends Array<unknown> = []> = Result['length'] extends N
  ? Result
  : ComputeRange<N, [...Result, Result['length']]>

type Index40 = ComputeRange<40>[number]

// Is this type a tuple?
type IsTuple<T> = T extends ReadonlyArray<unknown> & { length: infer Length }
  ? Length extends Index40
    ? T
    : never
  : never

// If this type is a tuple, what indices are allowed?
type AllowedIndexes<
  Tuple extends ReadonlyArray<unknown>,
  Keys extends number = never,
> = Tuple extends readonly []
  ? Keys
  : Tuple extends readonly [infer _, ...infer Tail]
    ? AllowedIndexes<Tail, Keys | Tail['length']>
    : Keys

export type DeepKeys<T, TDepth extends Array<unknown> = []> = TDepth['length'] extends 5
  ? never
  : unknown extends T
    ? string
    : T extends ReadonlyArray<unknown> & IsTuple<T>
      ? AllowedIndexes<T> | DeepKeysPrefix<T, AllowedIndexes<T>, TDepth>
      : T extends Array<unknown>
        ? DeepKeys<T[number], [...TDepth, unknown]>
        : T extends Date
          ? never
          : T extends object
            ? (keyof T & string) | DeepKeysPrefix<T, keyof T, TDepth>
            : never

type DeepKeysPrefix<T, TPrefix, TDepth extends Array<unknown>> = TPrefix extends keyof T &
  (number | string)
  ? `${TPrefix}.${DeepKeys<T[TPrefix], [...TDepth, unknown]> & string}`
  : never

export type DeepValue<T, TProp> = T extends null | undefined
  ? undefined
  : T extends object
    ? TProp extends `${infer TBranch}.${infer TDeepProp}`
      ? DeepValue<T[TBranch & keyof T], TDeepProp>
      : T[TProp & keyof T]
    : never

export type NoInfer<T> = [T][T extends unknown ? 0 : never]

export type Getter<TValue> = <TTValue = TValue>() => NoInfer<TTValue>

export type Prettify<T> = {
  [K in keyof T]: T[K]
} & unknown
