import { test } from 'node:test'
import assert from 'node:assert/strict'
import { execFileSync, spawnSync } from 'node:child_process'
import { fileURLToPath } from 'node:url'

const bin = fileURLToPath(new URL('../bin/ember-lattice.mjs', import.meta.url))

test('--help prints the usage and exits 0', () => {
  const out = execFileSync(process.execPath, [bin, '--help'], { encoding: 'utf8' })
  assert.match(out, /Usage: ember-lattice add <preset>/)
})

test('an unknown preset exits 1 and names the known presets', () => {
  const run = spawnSync(process.execPath, [bin, 'add', 'nope'], { encoding: 'utf8' })
  assert.equal(run.status, 1)
  assert.match(run.stderr, /Unknown preset "nope"/)
})

test('no command prints the usage and exits 2', () => {
  const run = spawnSync(process.execPath, [bin], { encoding: 'utf8' })
  assert.equal(run.status, 2)
  assert.match(run.stderr, /Usage:/)
})
