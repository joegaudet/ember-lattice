import { describe, expect, it } from 'vitest'
import {
  evaluate,
  LIMITS,
  mutateResultSchema,
  parseRowsRequest,
  rowOpSchema,
  rowsRequestSchema,
  rowsResponseSchema,
  transactionSchema,
  type AllowList,
} from '../src/index'

/**
 * A tiny JSON Schema (2020-12) checker for the keywords that the Lattice schemas use. It fails on
 * any keyword it does not know, so a schema cannot use a keyword that this check ignores.
 */
type S = Record<string, unknown>
const KNOWN = new Set([
  '$schema',
  '$id',
  '$defs',
  '$ref',
  'title',
  'description',
  'type',
  'enum',
  'const',
  'properties',
  'required',
  'additionalProperties',
  'items',
  'minItems',
  'maxItems',
  'minLength',
  'maxLength',
  'minimum',
  'maximum',
  'pattern',
  'oneOf',
  'anyOf',
  'not',
])
function typeOf(v: unknown): string {
  if (v === null) return 'null'
  if (Array.isArray(v)) return 'array'
  if (Number.isInteger(v)) return 'integer'
  return typeof v
}
function valid(schema: S, v: unknown, root: S = schema): boolean {
  for (const k of Object.keys(schema)) if (!KNOWN.has(k)) throw new Error(`unknown keyword ${k}`)
  if (schema.$ref) {
    const name = (schema.$ref as string).replace('#/$defs/', '')
    return valid((root.$defs as Record<string, S>)[name]!, v, root)
  }
  if (schema.type) {
    const types = ([] as string[]).concat(schema.type as string)
    const t = typeOf(v)
    if (!types.includes(t) && !(t === 'integer' && types.includes('number'))) return false
  }
  if (schema.enum && !(schema.enum as unknown[]).includes(v)) return false
  if ('const' in schema && schema.const !== v) return false
  if (typeof v === 'string') {
    if (schema.minLength !== undefined && v.length < (schema.minLength as number)) return false
    if (schema.maxLength !== undefined && v.length > (schema.maxLength as number)) return false
    if (schema.pattern && !new RegExp(schema.pattern as string, 'u').test(v)) return false
  }
  if (typeof v === 'number') {
    if (schema.minimum !== undefined && v < (schema.minimum as number)) return false
    if (schema.maximum !== undefined && v > (schema.maximum as number)) return false
  }
  if (Array.isArray(v)) {
    if (schema.minItems !== undefined && v.length < (schema.minItems as number)) return false
    if (schema.maxItems !== undefined && v.length > (schema.maxItems as number)) return false
    if (schema.items && !v.every(x => valid(schema.items as S, x, root))) return false
  }
  if (typeOf(v) === 'object') {
    const o = v as Record<string, unknown>
    const props = (schema.properties ?? {}) as Record<string, S>
    if (schema.required && !(schema.required as string[]).every(k => Object.hasOwn(o, k)))
      return false
    for (const k of Object.keys(o)) {
      if (Object.hasOwn(props, k)) {
        if (!valid(props[k]!, o[k], root)) return false
      } else if (schema.additionalProperties === false) return false
      else if (
        typeOf(schema.additionalProperties) === 'object' &&
        !valid(schema.additionalProperties as S, o[k], root)
      )
        return false
    }
  }
  if (schema.oneOf && (schema.oneOf as S[]).filter(s => valid(s, v, root)).length !== 1)
    return false
  if (schema.anyOf && !(schema.anyOf as S[]).some(s => valid(s, v, root))) return false
  if (schema.not && valid(schema.not as S, v, root)) return false
  return true
}

const allow: AllowList = [
  {
    name: 'id',
    type: 'number',
    key: true,
    filter: ['eq', 'ne', 'lt', 'lte', 'gt', 'gte', 'in', 'notIn', 'between'],
    sort: true,
  },
  {
    name: 'a',
    type: 'string',
    filter: ['eq', 'ne', 'in', 'notIn', 'contains', 'startsWith', 'endsWith', 'blank', 'notBlank'],
    sort: true,
    group: true,
    search: true,
    aggregate: ['count', 'first', 'last', 'min', 'max'],
  },
  { name: 'n', type: 'number', filter: ['gt', 'between'], aggregate: ['sum', 'avg'], group: true },
  { name: 'd', type: 'date', filter: ['inRange', 'lt'], sort: true },
]
const base = {
  v: 1,
  range: { start: 0, end: 10 },
  sort: [],
  filter: null,
  group: { by: [], keys: [] },
  aggregate: [],
}
const leaf = (x: object) => ({ ...base, filter: x })

const VALID: [string, unknown][] = [
  ['minimal', base],
  ['cursor first page', { ...base, range: { limit: 20 } }],
  ['cursor after', { ...base, range: { after: '[1]', limit: 20 } }],
  ['cursor before', { ...base, range: { before: '[1]', limit: 20 } }],
  ['sort with nulls', { ...base, sort: [{ column: 'a', dir: 'desc', nulls: 'first' }] }],
  ['blank leaf', leaf({ column: 'a', op: 'blank' })],
  ['in leaf', leaf({ column: 'id', op: 'in', value: [1, 2] })],
  ['between leaf', leaf({ column: 'n', op: 'between', value: [1, 2] })],
  [
    'inRange leaf',
    leaf({ column: 'd', op: 'inRange', value: ['2020-01-01', '2020-02-01T00:00:00Z'] }),
  ],
  [
    'tree',
    leaf({
      op: 'and',
      nodes: [
        { op: 'not', node: { column: 'a', op: 'contains', value: 'x' } },
        { op: 'or', nodes: [{ column: 'id', op: 'gte', value: 3 }] },
      ],
    }),
  ],
  [
    'full',
    {
      ...base,
      search: 'q',
      group: { by: ['a', 'n'], keys: [null] },
      aggregate: [
        { column: 'n', fn: 'sum', as: 'total_n' },
        { column: 'a', fn: 'count' },
      ],
      pivot: { by: ['n'], values: [{ column: 'n', fn: 'avg' }] },
      columns: ['a'],
      count: true,
    },
  ],
]

const INVALID: [string, unknown][] = [
  ['not an object', []],
  ['no v', { ...base, v: undefined }],
  ['v 2', { ...base, v: 2 }],
  ['extra key', { ...base, extra: 1 }],
  ['__proto__ key', JSON.parse(JSON.stringify(base).replace('{', '{"__proto__":{"x":1},'))],
  ['negative start', { ...base, range: { start: -1, end: 2 } }],
  ['fractional end', { ...base, range: { start: 0, end: 1.5 } }],
  ['empty range', { ...base, range: {} }],
  ['limit 0', { ...base, range: { limit: 0 } }],
  ['limit too big', { ...base, range: { limit: LIMITS.maxPage + 1 } }],
  ['after and before', { ...base, range: { after: 'x', before: 'y', limit: 2 } }],
  ['mixed range', { ...base, range: { start: 0, end: 2, limit: 2 } }],
  ['bad dir', { ...base, sort: [{ column: 'a', dir: 'up' }] }],
  ['bad nulls', { ...base, sort: [{ column: 'a', dir: 'asc', nulls: 'middle' }] }],
  [
    'too many sorts',
    {
      ...base,
      sort: Array.from({ length: LIMITS.maxSort + 1 }, () => ({ column: 'a', dir: 'asc' })),
    },
  ],
  ['unknown op', leaf({ column: 'a', op: 'like', value: 'x' })],
  ['blank with value', leaf({ column: 'a', op: 'blank', value: 'x' })],
  ['eq null', leaf({ column: 'a', op: 'eq', value: null })],
  ['eq without value', leaf({ column: 'a', op: 'eq' })],
  ['in empty', leaf({ column: 'id', op: 'in', value: [] })],
  [
    'in too long',
    leaf({ column: 'id', op: 'in', value: Array.from({ length: LIMITS.maxList + 1 }, () => 1) }),
  ],
  ['between three', leaf({ column: 'n', op: 'between', value: [1, 2, 3] })],
  ['and empty', leaf({ op: 'and', nodes: [] })],
  ['not with nodes', leaf({ op: 'not', nodes: [] })],
  ['leaf extra key', leaf({ column: 'a', op: 'eq', value: 'x', extra: 1 })],
  ['long value', leaf({ column: 'a', op: 'eq', value: 'x'.repeat(LIMITS.maxString + 1) })],
  ['long search', { ...base, search: 'x'.repeat(LIMITS.maxSearch + 1) }],
  ['NUL in value', leaf({ column: 'a', op: 'eq', value: 'a\u0000' })],
  ['NUL in search', { ...base, search: '\u0000' }],
  ['NUL in cursor', { ...base, range: { after: '\u0000', limit: 2 } }],
  ['NUL in group key', { ...base, group: { by: ['a'], keys: ['\u0000'] } }],
  ['bad fn', { ...base, aggregate: [{ column: 'n', fn: 'median' }] }],
  ['as __proto__', { ...base, aggregate: [{ column: 'n', fn: 'sum', as: '__proto__' }] }],
  ['as $count', { ...base, aggregate: [{ column: 'n', fn: 'sum', as: '$count' }] }],
  ['keys not array', { ...base, group: { by: ['a'], keys: 'x' } }],
  ['count string', { ...base, count: 'yes' }],
  ['group missing keys', { ...base, group: { by: [] } }],
]

/** Fail in parseRowsRequest only: they need the allow-list, or a rule JSON Schema cannot state. */
const PARSE_ONLY: [string, unknown][] = [
  ['unknown column', leaf({ column: 'zzz', op: 'eq', value: 'x' })],
  ['op not allowed', leaf({ column: 'n', op: 'eq', value: 1 })],
  ['value type', leaf({ column: 'n', op: 'gt', value: 'x' })],
  ['end before start', { ...base, range: { start: 5, end: 2 } }],
  ['too many keys', { ...base, group: { by: ['a'], keys: ['x', 'y'] } }],
  [
    'duplicate as',
    {
      ...base,
      aggregate: [
        { column: 'n', fn: 'sum', as: 'x' },
        { column: 'n', fn: 'avg', as: 'x' },
      ],
    },
  ],
]

describe('rowsRequestSchema agrees with parseRowsRequest', () => {
  it('is draft 2020-12 and takes its limits from LIMITS', () => {
    expect(rowsRequestSchema.$schema).toBe('https://json-schema.org/draft/2020-12/schema')
    expect(JSON.stringify(rowsRequestSchema)).toContain(`"maxItems":${LIMITS.maxList}`)
  })

  it.each(VALID)('accepts: %s', (_name, input) => {
    expect(valid(rowsRequestSchema, input)).toBe(true)
    expect(parseRowsRequest(input, allow)).toMatchObject({ ok: true })
  })

  it.each(INVALID)('rejects: %s', (_name, input) => {
    expect(valid(rowsRequestSchema, input)).toBe(false)
    expect(parseRowsRequest(input, allow)).toMatchObject({ ok: false })
  })

  it.each(PARSE_ONLY)('schema accepts, parse rejects: %s', (_name, input) => {
    expect(valid(rowsRequestSchema, input)).toBe(true)
    expect(parseRowsRequest(input, allow)).toMatchObject({ ok: false })
  })
})

describe('the other message schemas', () => {
  const rows = [
    { id: 1, a: 'x', n: 1, d: '2020-01-01' },
    { id: 2, a: null, n: 2, d: null },
  ]

  it('accept responses from the evaluator', () => {
    const responses = [
      evaluate(base as never, rows, allow),
      evaluate({ ...base, range: { limit: 1 } } as never, rows, allow),
      evaluate(
        {
          ...base,
          group: { by: ['a'], keys: [] },
          aggregate: [{ column: 'n', fn: 'sum' }],
          pivot: { by: ['n'], values: [{ column: 'n', fn: 'sum' }] },
        } as never,
        rows,
        allow,
      ),
    ]
    for (const r of responses) expect(valid(rowsResponseSchema, r)).toBe(true)
    expect(valid(rowsResponseSchema, { rows: [], count: -1 })).toBe(false)
    expect(valid(rowsResponseSchema, { count: 1 })).toBe(false)
  })

  it('check row ops, transactions and mutate results', () => {
    expect(valid(rowOpSchema, { type: 'add', row: { a: 1 }, route: ['x', null], index: 0 })).toBe(
      true,
    )
    expect(valid(rowOpSchema, { type: 'update', id: '1', changes: { a: 2 } })).toBe(true)
    expect(valid(rowOpSchema, { type: 'remove', id: '1' })).toBe(true)
    expect(valid(rowOpSchema, { type: 'remove' })).toBe(false)
    expect(valid(rowOpSchema, { type: 'drop', id: '1' })).toBe(false)

    const tx = {
      v: 1,
      route: ['eng'],
      add: [{ id: 3 }],
      addIndex: 0,
      update: [{ id: 1 }],
      remove: ['2'],
    }
    expect(valid(transactionSchema, tx)).toBe(true)
    expect(valid(transactionSchema, { ...tx, v: 2 })).toBe(false)
    expect(valid(transactionSchema, { ...tx, remove: [2] })).toBe(false)

    const ok = {
      results: [
        { status: 'ok', id: '1', row: { id: 1 } },
        { status: 'error', message: 'no' },
      ],
      transaction: tx,
    }
    expect(valid(mutateResultSchema, ok)).toBe(true)
    expect(valid(mutateResultSchema, { results: [{ status: 'error' }] })).toBe(false)
  })
})
