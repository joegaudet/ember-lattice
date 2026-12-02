// S5 Q4: run the engine off the main thread. Node worker_threads is a proxy for a Web Worker:
// no window, no document, only what a worker scope also has (WebAssembly, Intl, TextDecoder).
// Run: volta run --node 24.11.1 node --test s5/worker.test.mjs
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { Worker } from 'node:worker_threads'

const src = `
  const { parentPort } = require('node:worker_threads');
  import(${JSON.stringify(new URL('./engine.mjs', import.meta.url).href)}).then(async ({ loadEngine }) => {
    const { mod, stats } = await loadEngine();
    const m = new mod.Model('w', 'en', 'UTC', 'en');
    parentPort.on('message', ({ sheet, row, col, input }) => {
      m.setUserInput(sheet, row, col, input);
      parentPort.postMessage({ a1: m.getFormattedCellValue(0, 1, 1), b1: m.getFormattedCellValue(0, 1, 2) });
    });
    parentPort.postMessage({ ready: true, hasWindow: typeof window, hasDocument: typeof document, stats });
  });
`

test('the engine loads and recalcs inside a worker thread', async () => {
  const w = new Worker(src, { eval: true })
  const next = () =>
    new Promise((res, rej) => {
      w.once('message', res)
      w.once('error', rej)
    })
  const ready = await next()
  console.log(JSON.stringify(ready))
  assert.equal(ready.hasWindow, 'undefined')
  assert.equal(ready.hasDocument, 'undefined')
  w.postMessage({ sheet: 0, row: 1, col: 2, input: '=A1*2' })
  await next()
  w.postMessage({ sheet: 0, row: 1, col: 1, input: '21' })
  assert.deepEqual(await next(), { a1: '21', b1: '42' })
  await w.terminate()
})
