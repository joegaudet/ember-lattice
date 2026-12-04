// planCopy (ADR 0028): the text blocks of a copy, or a refusal. The checks run in this order:
// manyRanges (opt-in), tooLarge, failed, notLoaded.
import { module, test } from 'qunit'
import { planCopy } from '@ember-lattice/ember'
import type { GridRange } from '@ember-lattice/ember'

const range = (r0: number, r1: number, c0: number, c1: number): GridRange => ({
  minRowIndex: r0,
  maxRowIndex: r1,
  minColumnIndex: c0,
  maxColumnIndex: c1,
})
const text = (row: number, col: number) => `${row}:${col}`
const loaded = () => 'loaded' as const

module('Grid | planCopy', function () {
  test('gives one block of text for each range', function (assert) {
    const plan = planCopy([range(0, 1, 0, 1), range(3, 3, 2, 2)], {
      limit: 100,
      manyRanges: 'join',
      rowState: loaded,
      text,
    })
    assert.deepEqual(plan, {
      blocks: [
        [
          ['0:0', '0:1'],
          ['1:0', '1:1'],
        ],
        [['3:2']],
      ],
    })
  })

  test('refuses many ranges only when manyRanges is refuse, and allows shared rows or columns', function (assert) {
    const apart = [range(0, 0, 0, 0), range(2, 2, 1, 1)]
    const options = { limit: 100, rowState: loaded, text }
    assert.deepEqual(planCopy(apart, { ...options, manyRanges: 'refuse' }), {
      refused: 'manyRanges',
    })
    assert.true('blocks' in planCopy(apart, { ...options, manyRanges: 'join' }))
    const sameRows = [range(0, 1, 0, 0), range(0, 1, 3, 3)]
    const sameColumns = [range(0, 0, 1, 2), range(4, 5, 1, 2)]
    assert.true('blocks' in planCopy(sameRows, { ...options, manyRanges: 'refuse' }))
    assert.true('blocks' in planCopy(sameColumns, { ...options, manyRanges: 'refuse' }))
  })

  test('the checks run in the order manyRanges, tooLarge, failed, notLoaded', function (assert) {
    const ranges = [range(0, 9, 0, 0), range(20, 29, 5, 5)]
    const rowState = (row: number) => (row === 3 ? 'failed' : row === 4 ? 'notLoaded' : 'loaded')
    const plan = (limit: number, manyRanges: 'join' | 'refuse') =>
      planCopy(ranges, { limit, manyRanges, rowState, text })
    assert.deepEqual(plan(5, 'refuse'), { refused: 'manyRanges' })
    assert.deepEqual(plan(5, 'join'), { refused: 'tooLarge' })
    assert.deepEqual(plan(20, 'join'), { refused: 'failed' })
    const notLoaded = planCopy([range(0, 9, 0, 0)], {
      limit: 20,
      manyRanges: 'join',
      rowState: row => (row === 4 ? 'notLoaded' : 'loaded'),
      text,
    })
    assert.deepEqual(notLoaded, { refused: 'notLoaded' })
  })

  test('a limit of exactly the cell count copies', function (assert) {
    const plan = planCopy([range(0, 1, 0, 1)], {
      limit: 4,
      manyRanges: 'join',
      rowState: loaded,
      text,
    })
    assert.true('blocks' in plan)
  })
})
