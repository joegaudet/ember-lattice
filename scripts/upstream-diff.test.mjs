// Tests for scripts/upstream-diff.mjs (spike S12). They use no network: a fixture repo in a
// temp folder stands in for TanStack, and the script fetches from it with a file:// URL.
import assert from 'node:assert/strict'
import { execFileSync } from 'node:child_process'
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { pathToFileURL } from 'node:url'
import { after, before, describe, it } from 'node:test'

import { latestVersion, parsePins, parsePortMap, upstreamDiff } from './upstream-diff.mjs'

const git = (cwd, ...args) => execFileSync('git', args, { cwd, encoding: 'utf8', stdio: 'pipe' })

describe('parsePortMap', () => {
  it('reads the rows of the table and drops the header and the backticks', () => {
    const rows = parsePortMap(
      [
        '# Port map: @ember-lattice/core',
        '',
        '| Lattice path | Upstream path | Version | Changes in the port |',
        '|---|---|---|---|',
        '| `packages/core/src/a.ts` | `packages/table-core/src/a.ts` | 9.3.1 | Ember atoms |',
        '| packages/core/src/b.ts | src/b.ts | 9.3.0 | none |',
      ].join('\n'),
    )
    assert.deepEqual(rows, [
      {
        lattice: 'packages/core/src/a.ts',
        upstream: 'packages/table-core/src/a.ts',
        version: '9.3.1',
        changes: 'Ember atoms',
      },
      {
        lattice: 'packages/core/src/b.ts',
        upstream: 'src/b.ts',
        version: '9.3.0',
        changes: 'none',
      },
    ])
  })

  it('returns no rows for an empty map', () => {
    assert.deepEqual(parsePortMap('| A | B | C | D |\n|---|---|---|---|\n'), [])
  })
})

describe('parsePins', () => {
  it('reads the pinned version of each package from the root map', () => {
    const pins = parsePins(
      [
        '| Package | Upstream | Version | Map |',
        '|---|---|---|---|',
        '| `@ember-lattice/core` | `TanStack/table` | 9.3.1 (tag `@tanstack/table-core@9.3.1`) | x |',
        '| `@ember-lattice/virtual` | `TanStack/virtual` | 3.19.16 (tag `x`) | y |',
      ].join('\n'),
    )
    assert.deepEqual(pins, { '@ember-lattice/core': '9.3.1', '@ember-lattice/virtual': '3.19.16' })
  })
})

describe('latestVersion', () => {
  it('compares numbers, not text, and skips prereleases and other packages', () => {
    const tags = [
      '@tanstack/table-core@9.9.0',
      '@tanstack/table-core@9.10.0',
      '@tanstack/table-core@9.11.0-beta.1',
      '@tanstack/react-table@9.12.0',
    ]
    assert.equal(latestVersion(tags, '@tanstack/table-core@'), '9.10.0')
  })

  it('returns undefined when no tag matches', () => {
    assert.equal(latestVersion(['other@1.0.0'], '@tanstack/table-core@'), undefined)
  })
})

describe('upstreamDiff', () => {
  let root
  let remote
  let lattice
  let upstream

  const tag = version => git(remote, 'tag', `@tanstack/table-core@${version}`)
  const write = (file, text) => {
    mkdirSync(join(remote, file, '..'), { recursive: true })
    writeFileSync(join(remote, file), text)
  }

  before(() => {
    root = mkdtempSync(join(tmpdir(), 'upstream-diff-'))

    // The fake TanStack repo: 1.0.0, then 1.10.0 changes a.ts and adds c.ts, then a beta.
    remote = join(root, 'remote')
    mkdirSync(remote)
    git(remote, 'init', '-q', '-b', 'main')
    git(remote, 'config', 'user.email', 'test@example.com')
    git(remote, 'config', 'user.name', 'test')
    // A file:// fetch with --filter needs the server to permit it, as GitHub does.
    git(remote, 'config', 'uploadpack.allowFilter', 'true')
    write('packages/table-core/src/a.ts', 'export const a = 1\n')
    write('packages/table-core/src/b.ts', 'export const b = 1\n')
    git(remote, 'add', '.')
    git(remote, 'commit', '-q', '-m', 'one')
    tag('1.0.0')
    write('packages/table-core/src/a.ts', 'export const a = 2\n')
    write('packages/table-core/src/c.ts', 'export const c = 1\n')
    write('packages/react-table/src/d.ts', 'export const d = 1\n')
    git(remote, 'add', '.')
    git(remote, 'commit', '-q', '-m', 'two')
    tag('1.10.0')
    write('packages/table-core/src/e.ts', 'export const e = 1\n')
    git(remote, 'add', '.')
    git(remote, 'commit', '-q', '-m', 'three')
    tag('1.11.0-beta.0')

    // The Lattice repo: the root map pins 1.0.0, and the core map has two rows.
    lattice = join(root, 'lattice')
    mkdirSync(join(lattice, 'packages/core'), { recursive: true })
    writeFileSync(
      join(lattice, 'PORT_MAP.md'),
      '| Package | Upstream | Version | Map |\n|---|---|---|---|\n' +
        '| `@ember-lattice/core` | `TanStack/table` | 1.0.0 (tag `x`) | m |\n',
    )
    writeFileSync(
      join(lattice, 'packages/core/PORT_MAP.md'),
      '| Lattice path | Upstream path | Version | Changes |\n|---|---|---|---|\n' +
        '| `packages/core/src/a.ts` | `packages/table-core/src/a.ts` | 1.0.0 | none |\n' +
        '| `packages/core/src/b.ts` | `src/b.ts` | 1.0.0 | none |\n',
    )
    upstream = join(lattice, '.upstream')
  })

  after(() => rmSync(root, { recursive: true, force: true }))

  const project = () => ({
    name: 'table',
    package: '@ember-lattice/core',
    repo: pathToFileURL(remote).href,
    tagPrefix: '@tanstack/table-core@',
    dir: 'packages/table-core',
    map: 'packages/core/PORT_MAP.md',
  })

  const run = async options => {
    const lines = []
    const result = await upstreamDiff({
      root: lattice,
      upstreamDir: upstream,
      projects: [project()],
      log: line => lines.push(line),
      ...options,
    })
    return { result, out: lines.join('\n') }
  }

  it('diffs each mapped file from its pin to the newest stable tag', async () => {
    const { result, out } = await run()
    assert.equal(result[0].from, '1.0.0')
    assert.equal(result[0].to, '1.10.0')
    assert.match(out, /table: 1\.0\.0 -> 1\.10\.0/)
    assert.match(out, /-export const a = 1\n\+export const a = 2/)
    assert.match(out, /packages\/table-core\/src\/b\.ts: unchanged/)
    assert.deepEqual(result[0].changed, ['packages/table-core/src/a.ts'])
  })

  it('lists new upstream files that the map does not have, only in the package folder', async () => {
    const { result, out } = await run()
    assert.deepEqual(result[0].added, ['packages/table-core/src/c.ts'])
    assert.match(out, /packages\/table-core\/src\/c\.ts/)
    assert.doesNotMatch(out, /react-table/)
  })

  it('uses the version that --to gives', async () => {
    const { result, out } = await run({ to: '1.11.0-beta.0' })
    assert.equal(result[0].to, '1.11.0-beta.0')
    assert.deepEqual(result[0].added, [
      'packages/table-core/src/c.ts',
      'packages/table-core/src/e.ts',
    ])
    assert.match(out, /1\.0\.0 -> 1\.11\.0-beta\.0/)
  })

  it('never moves HEAD or the work tree of the upstream checkout', async () => {
    await run()
    const checkout = join(upstream, 'table')
    // The script only fetches tags. A clone made by hand keeps its checkout.
    assert.throws(() => git(checkout, 'rev-parse', '--verify', '-q', 'HEAD'))
    assert.equal(git(checkout, 'status', '--porcelain'), '')
  })
})
