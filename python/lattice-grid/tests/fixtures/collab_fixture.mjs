// Makes collab.json: client message sequences and the outputs of the Node collab server.
// The Python server must give the same outputs (tests/test_collab_cross.py).
//
// Run from the repo root:
//   volta run --node 24.11.1 node python/lattice-grid/tests/fixtures/collab_fixture.mjs
//
// The script bundles the TypeScript source (not `dist`) with esbuild, so it uses the current
// server code. The engine is IronCalc from `@ironcalc/wasm`, as in the Node server tests.
import { execSync } from 'node:child_process'
import { mkdtempSync, readFileSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join, resolve } from 'node:path'
import { createRequire } from 'node:module'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { scenarios, parseInputs } from './collab_scenarios.mjs'

const here = dirname(fileURLToPath(import.meta.url))
const root = resolve(here, '../../../..')
// pnpm does not hoist esbuild; take the one that vite uses.
const viteRequire = createRequire(createRequire(join(root, 'package.json')).resolve('vite'))
const { build } = viteRequire('esbuild')
const out = join(mkdtempSync(join(tmpdir(), 'lattice-collab-')), 'bundle.mjs')
await build({
  stdin: {
    contents: [
      "export { createDocServer, createMemoryStore, parseClientMessage } from './packages/server/src/collab/index.ts'",
      "export { createIronCalcEngine } from './packages/formula-ironcalc/src/index.ts'",
    ].join('\n'),
    resolveDir: root,
    loader: 'ts',
  },
  bundle: true,
  format: 'esm',
  platform: 'node',
  outfile: out,
  logLevel: 'warning',
})
const lib = await import(pathToFileURL(out).href)
const wasm = readFileSync(
  join(root, 'packages/formula-ironcalc/node_modules/@ironcalc/wasm/wasm_bg.wasm'),
)
const engine = () => lib.createIronCalcEngine({ wasm })

async function play(scenario) {
  const store = lib.createMemoryStore()
  const make = () =>
    lib.createDocServer({ store, engine, snapshotEvery: scenario.snapshotEvery ?? 100 })
  let server = make()
  await server.create('d1', scenario.doc)
  const log = []
  let conns = new Map()
  const conn = name => {
    let c = conns.get(name)
    if (!c) {
      c = server.connect(message => log.push({ to: name, message }))
      conns.set(name, c)
    }
    return c
  }
  for (const step of scenario.steps) {
    if (step.send) await conn(step.client).receive(step.send)
    else if (step.close) {
      conn(step.client).close()
      conns.delete(step.client)
    } else if (step.restart) {
      server = make()
      conns = new Map()
    } else if (step.snapshot) log.push({ snapshot: await server.snapshot('d1') })
    else if (step.docAt !== undefined) log.push({ docAt: await server.docAt('d1', step.docAt) })
    else if (step.history) log.push({ history: await server.history('d1') })
  }
  return log
}

const git = cmd => execSync(cmd, { cwd: root }).toString().trim()
const fixture = {
  note: 'Made by collab_fixture.mjs from the Node collab server. Do not edit.',
  source: {
    commit: git('git rev-parse HEAD'),
    dirty: git('git status --porcelain packages/server/src/collab packages/formula') !== '',
  },
  parse: parseInputs.map(([name, input]) => ({
    name,
    input,
    output: lib.parseClientMessage(input),
  })),
  scenarios: [],
}
for (const scenario of scenarios) {
  fixture.scenarios.push({ ...scenario, expected: await play(scenario) })
}
writeFileSync(join(here, 'collab.json'), JSON.stringify(fixture, null, 1) + '\n')
console.log(`collab.json: ${fixture.parse.length} parse cases, ${scenarios.length} scenarios`)
