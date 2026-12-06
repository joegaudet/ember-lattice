// The bundle cost of the template form (NFR-3 of docs/prd/2026-12-04-template-configuration).
//
//   node scripts/bundle-size.mjs
//
// It bundles two small apps with Vite, minified, from the built packages (run `pnpm build`
// first). Ember, Glimmer and the other peer packages stay outside the bundle: only the Lattice
// code counts. It prints the gzip size of each app and the difference.
//
// - engine: a grid in the engine form, with the sizing feature only.
// - template: a grid in the template form, with no `@features` (the default feature set).
import { mkdirSync, mkdtempSync, readFileSync, readdirSync, rmSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'
import { gzipSync } from 'node:zlib'

const ROOT = join(dirname(fileURLToPath(import.meta.url)), '..')

/** The limit of NFR-3: the template form costs at most 8 KB gzip more. */
export const LIMIT_BYTES = 8 * 1024

const APPS = {
  engine: `
import { LatticeGrid } from '@ember-lattice/ember'
import { columnSizingFeature, constructTable, emberReactivityBindings, tableFeatures } from '@ember-lattice/core'
const features = tableFeatures({ coreReactivityFeature: emberReactivityBindings(), columnSizingFeature })
export const table = constructTable({ features, data: [], columns: [] })
export { LatticeGrid }
`,
  template: `
import { LatticeGrid } from '@ember-lattice/ember'
export { LatticeGrid }
`,
}

/** Everything that is not a Lattice package stays outside the bundle. */
const external = id =>
  !id.startsWith('@ember-lattice/') && !id.startsWith('.') && !id.startsWith('/')

async function bundle(source) {
  const { build } = await import('vite')
  // In the test app, so the Lattice packages resolve. Git ignores `test-app/tmp`.
  const parent = join(ROOT, 'test-app', 'tmp')
  mkdirSync(parent, { recursive: true })
  const dir = mkdtempSync(join(parent, 'size-'))
  try {
    const entry = join(dir, 'entry.js')
    writeFileSync(entry, source)
    await build({
      root: ROOT,
      logLevel: 'silent',
      configFile: false,
      build: {
        outDir: join(dir, 'out'),
        minify: true,
        emptyOutDir: true,
        lib: { entry, formats: ['es'], fileName: 'app' },
        rollupOptions: { external },
      },
    })
    const out = join(dir, 'out')
    const code = readdirSync(out)
      .filter(file => file.endsWith('.js'))
      .map(file => readFileSync(join(out, file)))
    return gzipSync(Buffer.concat(code)).length
  } finally {
    rmSync(dir, { recursive: true, force: true })
  }
}

/** The gzip bytes of each app, and the difference. */
export async function measure() {
  const engine = await bundle(APPS.engine)
  const template = await bundle(APPS.template)
  return { engine, template, difference: template - engine }
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const result = await measure()
  const kb = bytes => `${(bytes / 1024).toFixed(1)} KB`
  console.log(
    `engine ${kb(result.engine)}, template ${kb(result.template)}, ` +
      `difference ${kb(result.difference)} (limit ${kb(LIMIT_BYTES)})`,
  )
}
