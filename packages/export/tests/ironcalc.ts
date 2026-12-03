// Loads `@ironcalc/wasm-xlsx` in Node, as `spikes/ironcalc/s5/engine.mjs` does.
import { readFileSync } from 'node:fs'
import { createRequire } from 'node:module'
import * as ironcalc from '@ironcalc/wasm-xlsx'

const require = createRequire(import.meta.url)

export function loadIronCalc() {
  ironcalc.initSync({ module: readFileSync(require.resolve('@ironcalc/wasm-xlsx/wasm_bg.wasm')) })
  return ironcalc
}

/** IronCalc's cell types, from `getCellType`. */
export const CellType = { number: 1, text: 2, boolean: 4 } as const
