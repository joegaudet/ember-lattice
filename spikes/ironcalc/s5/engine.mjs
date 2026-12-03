// Loads the npm @ironcalc/wasm (or wasm-xlsx) build in Node and records the load time.
import { readFileSync, statSync } from 'node:fs'
import { createRequire } from 'node:module'
import { gzipSync } from 'node:zlib'

const require = createRequire(import.meta.url)

export async function loadEngine(pkg = '@ironcalc/wasm') {
  const dir = require.resolve(`${pkg}/package.json`).replace(/package\.json$/, '')
  const wasmPath = `${dir}wasm_bg.wasm`
  const t0 = performance.now()
  const mod = await import(`${pkg}`)
  const bytes = readFileSync(wasmPath)
  const tRead = performance.now()
  const compiled = await WebAssembly.compile(bytes)
  const tCompile = performance.now()
  mod.initSync({ module: compiled })
  const tInit = performance.now()
  return {
    mod,
    stats: {
      pkg,
      wasmBytes: statSync(wasmPath).size,
      wasmGzipBytes: gzipSync(bytes, { level: 9 }).length,
      jsGlueBytes: statSync(`${dir}wasm.js`).size,
      importAndReadMs: +(tRead - t0).toFixed(1),
      compileMs: +(tCompile - tRead).toFixed(1),
      instantiateMs: +(tInit - tCompile).toFixed(1),
      totalMs: +(tInit - t0).toFixed(1),
    },
  }
}
