import { describe, expect, it } from 'vitest'
import type { FormulaEngine, SheetOp } from '@ember-lattice/formula'
import type { CollabDoc } from '../../server/src/index.ts'
import { createNet, nullEngine, stateOf } from './harness.ts'

const doc = (): CollabDoc => ({
  sheets: [
    {
      id: 's1',
      name: 'Sheet1',
      rows: ['r1', 'r2', 'r3', 'r4'],
      cols: ['c1', 'c2'],
      cells: [
        { row: 'r1', col: 'c1', value: 2 },
        { row: 'r2', col: 'c1', value: 3 },
        { row: 'r4', col: 'c1', formula: '=SUM({{c1,r1:c1,r3}})' },
      ],
    },
  ],
})

const set = (row: string, col: string, value: number): SheetOp => ({
  type: 'setCell',
  sheet: 's1',
  row,
  col,
  value,
})

const cell = (
  link: { book: { sheet(id: string): { cell(r: string, c: string): unknown } } },
  row: string,
  col: string,
) => link.book.sheet('s1').cell(row, col) as { value?: unknown; computed?: unknown } | undefined

async function setup() {
  const net = await createNet(doc())
  const a = await net.client('a', { name: 'Ann' })
  const b = await net.client('b', { name: 'Bob' })
  await net.flush()
  return { net, a, b }
}

describe('CollabSession', () => {
  it('loads the snapshot with the server values', async () => {
    const { a } = await setup()
    await a.session.ready
    expect(a.session.seq).toBe(0)
    expect(cell(a, 'r4', 'c1')?.computed).toBe(5)
  })

  it('applies a local op at once, sends it and takes the server values', async () => {
    const { net, a, b } = await setup()
    void a.session.apply([set('r3', 'c1', 10)])
    expect(cell(a, 'r3', 'c1')?.value).toBe(10)
    expect(a.session.pending).toBe(1)
    await net.flush()
    expect(a.session.pending).toBe(0)
    for (const link of [a, b]) expect(cell(link, 'r4', 'c1')?.computed).toBe(15)
    expect(stateOf(a.book)).toEqual(stateOf((await net.server.snapshot('d1')).doc))
  })

  it('shows the server value when the local engine of the view gives another one', async () => {
    const net = await createNet(doc())
    const wrong: FormulaEngine = {
      ...nullEngine(),
      apply: async () => [{ sheet: 's1', row: 'r4', col: 'c1', value: 999 }],
    }
    const a = await net.client('a', { engine: wrong })
    const b = await net.client('b')
    await net.flush()
    void b.session.apply([set('r3', 'c1', 10)])
    await net.flush()
    void a.session.apply([set('r3', 'c2', 1)])
    await net.flush()
    expect(cell(a, 'r4', 'c1')?.computed).toBe(15)
  })

  it('rebases pending ops: the last write to a cell in server order wins on every client', async () => {
    const { net, a, b } = await setup()
    void a.session.apply([set('r1', 'c2', 1)])
    void b.session.apply([set('r1', 'c2', 2)])
    await net.step(b, 'up')
    await net.step(a, 'up')
    // A gets the op of B while its own op waits: A keeps its own value on screen.
    await net.step(a, 'down')
    expect(cell(a, 'r1', 'c2')?.value).toBe(1)
    await net.flush()
    for (const link of [a, b]) expect(cell(link, 'r1', 'c2')?.value).toBe(1)
  })

  it('drops an edit to a row that another user deleted, and tells the user', async () => {
    const { net, a, b } = await setup()
    const dropped: SheetOp[][] = []
    b.session.onDrop = ops => dropped.push(ops)
    void a.session.apply([{ type: 'deleteRows', sheet: 's1', ids: ['r2'] }])
    void b.session.apply([set('r2', 'c2', 7)])
    await net.flush()
    expect(dropped).toEqual([[set('r2', 'c2', 7)]])
    for (const link of [a, b]) expect(link.book.sheet('s1').rows).toEqual(['r1', 'r3', 'r4'])
    expect(stateOf(b.book)).toEqual(stateOf(a.book))
  })

  it('keeps ops while offline and sends them again after a reconnect', async () => {
    const { net, a, b } = await setup()
    void a.session.apply([set('r1', 'c2', 1)])
    await net.step(a, 'up')
    net.disconnect(a)
    void a.session.apply([set('r2', 'c2', 2)])
    void b.session.apply([set('r3', 'c2', 3)])
    await net.flush()
    net.connect(a)
    await net.flush()
    expect((await net.server.history('d1')).map(e => e.clientId)).toEqual(['a', 'b', 'a'])
    expect(stateOf(a.book)).toEqual(stateOf(b.book))
    expect(cell(a, 'r3', 'c2')?.value).toBe(3)
  })

  it('shows presence with a color, a lock hint while a user edits, and expires it', async () => {
    let now = 0
    const net = await createNet(doc())
    const a = await net.client('a', { name: 'Ann' })
    const b = await net.client('b', { name: 'Bob', now: () => now })
    const seen: number[] = []
    b.session.onPresence = peers => seen.push(peers.length)
    await net.flush()
    const at = { sheet: 's1', row: 'r1', col: 'c1' }
    a.session.setPresence({ cursor: at, selection: null })
    a.session.setEditing(at)
    await net.flush()
    const [peer] = b.session.peers
    expect(peer).toMatchObject({ clientId: 'a', name: 'Ann', cursor: at, editing: at })
    expect(peer?.color).toMatch(/^#[0-9a-f]{6}$/)
    expect(b.session.lockAt('s1', 'r1', 'c1')?.clientId).toBe('a')
    expect(b.session.lockAt('s1', 'r2', 'c1')).toBeUndefined()
    expect(seen.at(-1)).toBe(1)
    now = 31_000
    expect(b.session.peers).toEqual([])
    net.disconnect(a)
    net.connect(a)
    a.session.setPresence({ cursor: at, selection: null })
    await net.flush()
    expect(b.session.peers).toHaveLength(1)
    net.disconnect(a)
    await net.flush()
    expect(b.session.peers).toEqual([])
  })

  it('undoes only its own ops, and not over a later write of another user', async () => {
    const { net, a, b } = await setup()
    void a.session.apply([set('r1', 'c1', 100), set('r2', 'c1', 200)])
    await net.flush()
    void b.session.apply([set('r2', 'c1', 300)])
    await net.flush()
    void a.session.undo()
    await net.flush()
    for (const link of [a, b]) {
      expect(cell(link, 'r1', 'c1')?.value).toBe(2)
      expect(cell(link, 'r2', 'c1')?.value).toBe(300)
    }
    expect(a.session.canUndo).toBe(false)
  })
})
