// S6: run the shared fixture on the WASI shim with node:wasi.
// Run: volta run --node 24.11.1 node --no-warnings s6/node-run.mjs
import { createHash } from 'node:crypto'
import { readFileSync, writeFileSync } from 'node:fs'
import { WASI } from 'node:wasi'

const here = p => new URL(p, import.meta.url)
const fx = JSON.parse(readFileSync(here('./fixture.json'), 'utf8'))
const t0 = performance.now()
const wasi = new WASI({ version: 'preview1' })
const { instance } = await WebAssembly.instantiate(
  readFileSync(here('../../../wasm/ironcalc-wasi/target/wasm32-wasip1/release/ironcalc_wasi.wasm')),
  wasi.getImportObject(),
)
wasi.initialize(instance) // a reactor module: no _start
const loadMs = performance.now() - t0
const x = instance.exports
const enc = new TextEncoder(),
  dec = new TextDecoder()

function withStr(s, fn) {
  const b = enc.encode(s)
  const p = x.ic_alloc(b.length)
  new Uint8Array(x.memory.buffer, p, b.length).set(b)
  try {
    return fn(p, b.length)
  } finally {
    x.ic_free(p, b.length)
  }
}
function takeStr(packed) {
  const ptr = Number(packed >> 32n),
    len = Number(packed & 0xffffffffn)
  const s = dec.decode(new Uint8Array(x.memory.buffer, ptr, len))
  x.ic_free(ptr, len)
  return s
}
const ok = (rc, what) => {
  if (rc !== 0) throw new Error(`${what}: rc=${rc} ${takeStr(x.ic_last_error())}`)
}
const set = (s, r, c, v) =>
  ok(
    withStr(v, (p, l) => x.ic_set(h, s + 1, r, c, p, l)),
    `set ${s},${r},${c}`,
  )

// The workbook starts with "Sheet1". The fixture sheets are added after it, so fixture sheet i is engine sheet i + 1.
const h = x.ic_new()
for (const s of fx.sheets)
  ok(
    withStr(s, (p, l) => x.ic_add_sheet(h, p, l)),
    `add ${s}`,
  )
for (const [n, f] of fx.names)
  ok(
    withStr(n, (np, nl) => withStr(f, (fp, fl) => x.ic_define_name(h, np, nl, fp, fl))),
    `name ${n}`,
  )
for (const [s, r, c, v] of fx.cells) set(s, r, c, v)
const g = fx.generated
for (let r = 1; r <= g.rows; r++) set(g.sheet, r, g.col, g.formula)
const t1 = performance.now()
ok(x.ic_evaluate(h), 'eval')
const evalMs = performance.now() - t1
const read = list =>
  list.map(([s, r, c]) => [
    s,
    r,
    c,
    takeStr(x.ic_get(h, s + 1, r, c)),
    takeStr(x.ic_get_raw(h, s + 1, r, c)),
  ])
const before = read(fx.expect)
const raws = []
for (let r = 1; r <= g.rows; r++) raws.push(takeStr(x.ic_get_raw(h, g.sheet + 1, r, g.col)))
const generatedSha256 = createHash('sha256').update(raws.join('\n')).digest('hex')
const fmts = []
for (let r = 1; r <= g.rows; r++) fmts.push(takeStr(x.ic_get(h, g.sheet + 1, r, g.col)))
const generatedFormattedSha256 = createHash('sha256').update(fmts.join('\n')).digest('hex')
const [es, er, ec, ev] = fx.edit
set(es, er, ec, ev)
ok(x.ic_evaluate(h), 'eval2')
const after = read(fx.expectAfterEdit)
const out = {
  host: `node ${process.version} node:wasi`,
  loadMs: +loadMs.toFixed(1),
  evalMs: +evalMs.toFixed(1),
  generatedSha256,
  generatedFormattedSha256,
  before,
  after,
}
writeFileSync(here('../results/s6-node.json'), JSON.stringify(out, null, 1))
console.log(JSON.stringify({ ...out, before: before.length, after: after.length }))
