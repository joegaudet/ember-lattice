import { describe, expect, it } from 'vitest'
import {
  conformanceCases,
  evaluate,
  LIMITS,
  parseRowsRequest,
  rowsRequestSchema,
  type AllowList,
  type ProtocolIssue,
  type Row,
  type RowsRequest,
} from '../src/index'

const suite = conformanceCases()
const parentSet = suite.datasets['tree_parent']!
const pathSet = suite.datasets['tree_path']!

const base: RowsRequest = {
  v: 1,
  range: { start: 0, end: 100 },
  sort: [],
  filter: null,
  group: { by: [], keys: [] },
  aggregate: [],
}
const req = (r: Partial<RowsRequest>): RowsRequest => ({ ...base, ...r })

function codes(input: unknown, allow: AllowList): ProtocolIssue['code'][] {
  const r = parseRowsRequest(input, allow)
  return r.ok ? [] : r.errors.map(e => e.code)
}

/** The rows without the tree column, so the two datasets compare. */
const strip = (rows: Row[]) =>
  rows.map(r =>
    Object.fromEntries(Object.entries(r).filter(([k]) => k !== 'parent_id' && k !== 'path')),
  )

describe('tree: parseRowsRequest', () => {
  it('accepts a tree path and returns a fresh copy', () => {
    const input = req({ tree: { keys: [2, 4] } })
    const r = parseRowsRequest(input, parentSet.columns)
    expect(r).toEqual({ ok: true, value: input })
    if (r.ok) expect(r.value.tree).not.toBe(input.tree)
  })

  it('rejects tree when the allow-list has no tree column', () => {
    expect(codes(req({ tree: { keys: [] } }), suite.datasets['people']!.columns)).toContain(
      'invalid',
    )
  })

  it('rejects tree with group, pivot or aggregate', () => {
    const allow: AllowList = [
      ...parentSet.columns.map(c => (c.name === 'name' ? { ...c, group: true } : c)),
    ]
    expect(codes(req({ tree: { keys: [] }, group: { by: ['name'], keys: [] } }), allow)).toContain(
      'invalid',
    )
    expect(
      codes(req({ tree: { keys: [] }, pivot: { by: ['name'], values: [] } }), allow),
    ).toContain('invalid')
    expect(
      codes(req({ tree: { keys: [] }, aggregate: [{ column: 'size', fn: 'sum' }] }), allow),
    ).toContain('invalid')
  })

  it('rejects keys of the wrong type, null keys and fractions', () => {
    for (const k of ['2', null, 1.5, true]) {
      expect(codes(req({ tree: { keys: [k as number] } }), parentSet.columns), String(k)).toContain(
        'invalid',
      )
    }
  })

  it('rejects a path deeper than LIMITS.maxTreeDepth', () => {
    const keys = Array.from({ length: LIMITS.maxTreeDepth + 1 }, (_, i) => i + 1)
    expect(codes(req({ tree: { keys } }), parentSet.columns)).toContain('too_deep')
    expect(codes(req({ tree: { keys: keys.slice(1) } }), parentSet.columns)).toEqual([])
  })

  it('rejects unknown keys in tree and a tree that is not an object', () => {
    expect(codes({ ...base, tree: { keys: [], depth: 1 } }, parentSet.columns)).toContain(
      'unknown_key',
    )
    expect(codes({ ...base, tree: [] }, parentSet.columns)).toContain('invalid')
  })

  it('rejects a string key with the path separator, and a NUL', () => {
    const allow: AllowList = [
      { name: 'id', type: 'string', key: true, sort: true },
      { name: 'path', type: 'string', path: true },
    ]
    expect(codes(req({ tree: { keys: ['a'] } }), allow)).toEqual([])
    expect(codes(req({ tree: { keys: ['a/b'] } }), allow)).toContain('invalid')
    expect(codes(req({ tree: { keys: ['a\u0000'] } }), allow)).toContain('bad_string')
  })

  it('the JSON Schema has tree', () => {
    expect(Object.keys(rowsRequestSchema.properties)).toContain('tree')
  })
})

describe('tree: evaluate', () => {
  const run = (r: RowsRequest, d = parentSet) => evaluate(r, d.rows, d.columns)

  it('returns the roots with the count of their children', () => {
    const res = run(req({ tree: { keys: [] } }))
    expect(res.rows.map(r => [r['id'], r['$count']])).toEqual([
      [1, 2],
      [2, 2],
      [3, 0],
    ])
    expect(res.count).toBe(3)
  })

  it('returns the children of a path', () => {
    expect(run(req({ tree: { keys: [2, 4] } })).rows.map(r => r['id'])).toEqual([8, 9, 11])
  })

  it('returns no rows for a path that is not a real chain', () => {
    expect(run(req({ tree: { keys: [1, 4] } })).rows).toEqual([])
  })

  it('counts only the children that match the filter and the search', () => {
    const res = run(req({ tree: { keys: [2] }, filter: { column: 'size', op: 'gt', value: 2 } }))
    expect(res.rows.map(r => [r['id'], r['$count']])).toEqual([
      [4, 1],
      [5, 0],
    ])
  })

  it('without tree, the rows are flat as before', () => {
    expect(run(base).rows).toHaveLength(parentSet.rows.length)
    expect(run(base).rows[0]).not.toHaveProperty('$count')
  })

  it('gives the same rows for the parent-id and the path variants', () => {
    const trees = suite.cases.filter(c => c.dataset === 'tree_parent' && 'expected' in c)
    expect(trees.length).toBeGreaterThan(5)
    for (const c of trees) {
      if (!('expected' in c)) continue
      const a = run(c.request, parentSet)
      const b = run(c.request, pathSet)
      expect(strip(b.rows), c.name).toEqual(strip(a.rows))
      expect(b.count, c.name).toBe(a.count)
    }
  })

  it('the count of a child level equals the $count of its parent row', () => {
    const walk = (keys: number[]) => {
      for (const row of run(req({ tree: { keys } })).rows) {
        const path = [...keys, row['id'] as number]
        const child = run(req({ tree: { keys: path }, count: true }))
        expect(child.count, JSON.stringify(path)).toBe(row['$count'])
        if ((row['$count'] as number) > 0) walk(path)
      }
    }
    walk([])
  })
})
