// Makes collab.json: client message sequences and the outputs of the Node collab server, for
// the Ruby cross-implementation spec (spec/lattice/grid/collab/cross_spec.rb).
//
// Run from the repo root: volta run --node 24.11.1 node ruby/lattice-grid/spec/fixtures/collab/generate.mjs
//
// The script bundles the TypeScript source (not dist) with esbuild, so it always runs the
// current server. It uses the npm IronCalc build, as the Node server does.
import { readFileSync, writeFileSync, mkdtempSync } from 'node:fs'
import { createRequire } from 'node:module'
import { tmpdir } from 'node:os'
import { dirname, join, resolve } from 'node:path'
import { fileURLToPath, pathToFileURL } from 'node:url'
import { SCENARIOS, PARSE_CASES } from './scenarios.mjs'

const here = dirname(fileURLToPath(import.meta.url))
const root = resolve(here, '../../../../..')
// esbuild comes with tsup, a dev dependency of packages/server.
const fromServer = createRequire(join(root, 'packages/server/package.json'))
const { build } = createRequire(fromServer.resolve('tsup/package.json'))('esbuild')
const pkg = name => join(root, 'packages', name, 'src/index.ts')

const out = join(mkdtempSync(join(tmpdir(), 'lattice-collab-')), 'bundle.mjs')
await build({
  stdin: {
    contents: `export * from ${JSON.stringify(join(root, 'packages/server/src/collab/index.ts'))}
export { createIronCalcEngine } from ${JSON.stringify(pkg('formula-ironcalc'))}`,
    resolveDir: root,
    loader: 'ts',
  },
  bundle: true,
  platform: 'node',
  format: 'esm',
  outfile: out,
  alias: { '@ember-lattice/formula': pkg('formula') },
  nodePaths: [join(root, 'packages/formula-ironcalc/node_modules'), join(root, 'packages/server/node_modules')],
  logLevel: 'warning',
})
const lib = await import(pathToFileURL(out).href)
const require = createRequire(join(root, 'packages/formula-ironcalc/package.json'))
const wasm = readFileSync(require.resolve('@ironcalc/wasm/wasm_bg.wasm'))
const engine = () => lib.createIronCalcEngine({ wasm })

async function run({ name, doc, snapshotEvery, steps, docAt = [] }) {
  const store = lib.createMemoryStore()
  const server = lib.createDocServer({ store, engine, snapshotEvery })
  await server.create('d1', doc)
  const conns = {}
  const inboxes = {}
  for (const [kind, client, message] of steps) {
    if (kind === 'connect') {
      inboxes[client] ??= []
      conns[client] = server.connect(m => inboxes[client].push(structuredClone(m)))
    } else if (kind === 'send') await conns[client].receive(message)
    else conns[client].close()
  }
  return {
    name,
    doc,
    snapshotEvery,
    steps,
    inboxes,
    snapshot: await server.snapshot('d1'),
    history: await server.history('d1'),
    docAt: await Promise.all(docAt.map(async seq => ({ seq, doc: await server.docAt('d1', seq) }))),
  }
}

const scenarios = []
for (const s of SCENARIOS) scenarios.push(await run(s))
const parse = PARSE_CASES.map(input => ({ input, output: lib.parseClientMessage(input) }))
writeFileSync(join(here, 'collab.json'), `${JSON.stringify({ scenarios, parse }, null, 1)}\n`)
console.log(`wrote ${scenarios.length} scenarios and ${parse.length} parse cases`)
