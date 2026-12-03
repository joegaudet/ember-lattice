import { Worker } from 'node:worker_threads'
import { afterEach, expect, it } from 'vitest'
import type { PortLike } from '../src/index.ts'
import { createWorkerEngine } from '../src/index.ts'
import { WASM_PATH } from './load.ts'

let worker: Worker | undefined
afterEach(() => worker?.terminate())

// Node's `Worker` is an EventEmitter; a browser `Worker` has `addEventListener`.
function port(w: Worker): PortLike {
  return {
    postMessage: message => w.postMessage(message),
    addEventListener: (_type, listener) => w.on('message', data => listener({ data })),
  }
}

it('runs the engine in a worker thread and gives errors back as rejections', async () => {
  worker = new Worker(new URL('./worker-entry.ts', import.meta.url), { argv: [WASM_PATH] })
  const engine = createWorkerEngine(port(worker))
  await engine.load({
    sheets: [
      {
        id: 's1',
        name: 'Sheet1',
        rows: ['r1', 'r2'],
        cols: ['c1', 'c2'],
        cells: [{ row: 'r1', col: 'c2', formula: '={{c1,r1}}*2' }],
      },
    ],
  })
  expect(engine.functions().length).toBeGreaterThan(100)
  const changes = await engine.apply([
    { type: 'setCell', sheet: 's1', row: 'r1', col: 'c1', value: 21 },
  ])
  expect(changes).toHaveLength(2)
  expect(changes).toEqual(
    expect.arrayContaining([
      { sheet: 's1', row: 'r1', col: 'c1', value: 21 },
      { sheet: 's1', row: 'r1', col: 'c2', value: 42 },
    ]),
  )
  expect(await engine.evaluate('s1', '={{c2,r1}}+1')).toBe(43)
  await expect(engine.evaluate('s9', '=1')).rejects.toThrow(/s9/)
})
