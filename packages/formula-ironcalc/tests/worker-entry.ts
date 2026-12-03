// The worker side of `worker.test.ts`. Node runs this file with type stripping, so it uses
// only erasable TypeScript. It loads the built package, as an app worker does.
import { readFileSync } from 'node:fs'
import { parentPort } from 'node:worker_threads'
import { createIronCalcEngine, serveEngine } from '../dist/index.js'
import type { PortLike } from '../dist/index.js'

const wasm = readFileSync(process.argv[2] ?? '')
serveEngine(parentPort as unknown as PortLike, () => createIronCalcEngine({ wasm }))
