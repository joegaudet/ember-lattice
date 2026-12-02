// Builds dist/lattice.css: the source files in src/, in the order of src/index.css imports.
// One file keeps the cascade layer order fixed for the app.
import { mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const root = dirname(fileURLToPath(import.meta.url))
const index = readFileSync(join(root, 'src/index.css'), 'utf8')
const parts = [...index.matchAll(/@import\s+'\.\/([^']+)';/g)].map(m => m[1])
const css = parts
  .map(file => `/* ${file} */\n${readFileSync(join(root, 'src', file), 'utf8')}`)
  .join('\n')
mkdirSync(join(root, 'dist'), { recursive: true })
writeFileSync(join(root, 'dist/lattice.css'), css)
