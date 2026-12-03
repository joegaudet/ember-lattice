import { describe, expect, it } from 'vitest'
import { matchesFilter, type AllowList } from '../src/index'

const allow: AllowList = [
  { name: 'name', type: 'string' },
  { name: 'age', type: 'number' },
  { name: 'born', type: 'date' },
]

describe('matchesFilter', () => {
  it('keeps a row only when the tree is true', () => {
    const row = { name: 'Ada', age: 36, born: '1815-12-10' }
    expect(matchesFilter({ column: 'name', op: 'contains', value: 'd' }, row, allow)).toBe(true)
    expect(matchesFilter({ column: 'age', op: 'gt', value: 40 }, row, allow)).toBe(false)
    expect(
      matchesFilter(
        {
          op: 'or',
          nodes: [
            { column: 'age', op: 'gt', value: 40 },
            { column: 'born', op: 'lt', value: '1900-01-01' },
          ],
        },
        row,
        allow,
      ),
    ).toBe(true)
  })

  it('uses three-valued logic: a compare with null is unknown, and not unknown is unknown', () => {
    const row = { name: 'Ada', age: null }
    expect(matchesFilter({ column: 'age', op: 'lt', value: 5 }, row, allow)).toBe(false)
    expect(
      matchesFilter({ op: 'not', node: { column: 'age', op: 'lt', value: 5 } }, row, allow),
    ).toBe(false)
    expect(matchesFilter({ column: 'age', op: 'blank' }, row, allow)).toBe(true)
  })
})
