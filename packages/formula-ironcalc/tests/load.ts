// Loads the IronCalc engine in Node. Node cannot fetch the `.wasm` file by URL, so the test
// gives the bytes.
import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import { createIronCalcEngine } from '../src/index.ts'

const require = createRequire(import.meta.url)
export const WASM_PATH = require.resolve('@ironcalc/wasm/wasm_bg.wasm')

export const wasmBytes = () => readFileSync(WASM_PATH)

export const newEngine = () => createIronCalcEngine({ wasm: wasmBytes() })
