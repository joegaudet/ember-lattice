// The release workflows' promises, checked: nothing publishes on a push or a merge, only a
// pushed v* tag (release.yml) or a confirmed manual dispatch (bootstrap-publish.yml) does, and
// the tag check refuses a tag that doesn't match the packages.
//
// The root has no YAML parser, so these read the workflow files as text, one top-level key or
// job at a time, with comments stripped.
import { test } from 'node:test'
import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import {
  existsSync,
  mkdtempSync,
  mkdirSync,
  readFileSync,
  readdirSync,
  rmSync,
  writeFileSync,
} from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { fileURLToPath } from 'node:url'

const WORKFLOWS = join(dirname(fileURLToPath(import.meta.url)), '..', '.github', 'workflows')
const read = file => readFileSync(join(WORKFLOWS, file), 'utf8')

/** The text without YAML comments (a `#` at the start of a line or after whitespace). */
const uncommented = source =>
  source
    .split('\n')
    .map(line => line.replace(/(^|\s)#.*$/, ''))
    .filter(line => line.trim())
    .join('\n')

const depth = line => line.match(/^ */)[0].length

/** The lines of `key:` at the given indent, up to the next line that isn't nested under it. */
function block(source, key, indent = '') {
  const lines = uncommented(source).split('\n')
  const start = lines.findIndex(line => new RegExp(`^${indent}${key}:( |$)`).test(line))
  assert.notEqual(start, -1, `\`${indent}${key}:\` is in the workflow`)
  const end = lines.findIndex((line, i) => i > start && depth(line) <= indent.length)
  return lines.slice(start, end === -1 ? undefined : end).join('\n')
}

/** The names directly under a block's key (one indent level deeper). */
const childKeys = (text, indent) =>
  text
    .split('\n')
    .slice(1)
    .map(line => line.match(new RegExp(`^${indent}([\\w-]+):`))?.[1])
    .filter(Boolean)

const job = (source, name) => block(source, name, '  ')

// bootstrap-publish.yml is one-shot: it is deleted once every package has been published, and
// restored from history when a new package needs its first publish.
const bootstrap = {
  skip: !existsSync(join(WORKFLOWS, 'bootstrap-publish.yml')) && 'bootstrap-publish.yml is deleted',
}

// The commands that put a package on a registry: npm, RubyGems.org or PyPI.
const PUBLISHES =
  /\bpnpm (run )?release\b|\bnpm publish\b|\bchangeset publish\b|scripts\/publish\.mjs|\bgem push\b|gh-action-pypi-publish/

test('release.yml runs on pushes to main and v* tags, nothing else', () => {
  const on = block(read('release.yml'), 'on')
  assert.deepEqual(childKeys(on, '  '), ['push'])
  assert.match(on, /branches: \[main\]/)
  assert.match(on, /tags: \['v\*'\]/)
})

test('release.yml publishes only from a v* tag', () => {
  const source = read('release.yml')
  assert.deepEqual(childKeys(block(source, 'jobs'), '  '), [
    'version',
    'publish',
    'native',
    'pypi',
    'rubygems',
  ])

  const publish = job(source, 'publish')
  assert.match(publish, /^ {4}if: startsWith\(github\.ref, 'refs\/tags\/v'\)$/m)
  assert.match(publish, PUBLISHES)
  // OIDC trusted publishing: no long-lived token in the job.
  assert.match(publish, /id-token: write/)
  assert.doesNotMatch(publish, /NPM_TOKEN|NODE_AUTH_TOKEN/)
  // The tag is checked against main and the packages before anything is built.
  assert.ok(publish.indexOf('merge-base --is-ancestor') < publish.indexOf('pnpm release'))
})

// The gem and the Python package have their own version, so the same v* tag publishes them only
// when the registry does not list that version yet.
test('release.yml builds the gem and the Python package from a v* tag, with no publish rights', () => {
  const native = job(read('release.yml'), 'native')
  assert.match(native, /^ {4}if: startsWith\(github\.ref, 'refs\/tags\/v'\)$/m)
  assert.doesNotMatch(native, /id-token/)
  assert.doesNotMatch(native, PUBLISHES)
  // Only code on main. The tag check comes before the build.
  assert.ok(native.indexOf('merge-base --is-ancestor') < native.indexOf('cargo build'))
  // Only the versions that the registries do not list yet.
  assert.match(native, /https:\/\/pypi\.org\/pypi\/\$name\/\$version\/json/)
  assert.match(
    native,
    /https:\/\/rubygems\.org\/api\/v2\/rubygems\/\$name\/versions\/\$version\.json/,
  )
  // ADR 0020: the wheel and the gem contain the IronCalc module.
  assert.match(native, /cargo build --locked --release --target wasm32-wasip1/)
  assert.match(native, /python\/lattice-grid\/src\/lattice_grid\/collab\/ironcalc\.wasm/)
  assert.match(native, /ruby\/lattice-grid\/wasm\//)
  assert.match(native, /python -m build/)
  assert.match(native, /gem build/)
  // A release job never restores a cache that an unprivileged job can write.
  assert.doesNotMatch(native, /actions\/cache@/)
})

test('release.yml publishes to PyPI and RubyGems.org with OIDC, each from its environment', () => {
  const source = read('release.yml')

  const pypi = job(source, 'pypi')
  assert.match(pypi, /^ {4}needs: native$/m)
  assert.match(pypi, /^ {4}environment: pypi$/m)
  assert.match(pypi, /id-token: write/)
  assert.match(pypi, /uses: pypa\/gh-action-pypi-publish@/)
  assert.doesNotMatch(pypi, /password:|secrets\./)

  const gems = job(source, 'rubygems')
  assert.match(gems, /^ {4}needs: native$/m)
  assert.match(gems, /^ {4}environment: rubygems$/m)
  assert.match(gems, /id-token: write/)
  assert.match(gems, /uses: rubygems\/configure-rubygems-credentials@/)
  assert.match(gems, /gem push/)
  assert.doesNotMatch(gems, /api-token:|secrets\./)
})

test("release.yml's version job only opens the version PR, and needs the release App", () => {
  const version = job(read('release.yml'), 'version')
  assert.match(
    version,
    /^ {4}if: github\.ref == 'refs\/heads\/main' && vars\.RELEASE_APP_CLIENT_ID != ''$/m,
  )
  assert.match(version, /client-id: \$\{\{ vars\.RELEASE_APP_CLIENT_ID \}\}/)
  assert.match(version, /private-key: \$\{\{ secrets\.RELEASE_APP_PRIVATE_KEY \}\}/)
  assert.match(version, /github-token: \$\{\{ steps\.app-token\.outputs\.token \}\}/)
  assert.doesNotMatch(version, PUBLISHES)
  // changesets/action publishes only when given a publish script.
  assert.doesNotMatch(version, /publish/)
})

test(
  'bootstrap-publish.yml runs only when dispatched by hand, and asks for confirmation',
  bootstrap,
  () => {
    const source = read('bootstrap-publish.yml')
    assert.deepEqual(childKeys(block(source, 'on'), '  '), ['workflow_dispatch'])

    const run = job(source, 'bootstrap')
    assert.match(run, /inputs\.confirm == 'publish'/)
    assert.match(run, /github\.ref == 'refs\/heads\/main'/)
    assert.match(run, /startsWith\(github\.ref, 'refs\/heads\/changeset-release\/'\)/)
    assert.match(run, /^ {4}environment: npm-bootstrap$/m)
    assert.match(run, /NODE_AUTH_TOKEN: \$\{\{ secrets\.NPM_TOKEN \}\}/)
  },
)

test("bootstrap-publish.yml's instructions name this repository and scope", bootstrap, () => {
  const source = read('bootstrap-publish.yml')
  assert.match(source, /joegaudet\/ember-lattice/)
  assert.match(source, /@ember-lattice\//)
  assert.doesNotMatch(source, /ember-marquetry|ember-formwright/)
})

test('no other workflow publishes', () => {
  const others = readdirSync(WORKFLOWS).filter(
    file => /\.ya?ml$/.test(file) && !['release.yml', 'bootstrap-publish.yml'].includes(file),
  )
  for (const file of others) {
    assert.doesNotMatch(uncommented(read(file)), PUBLISHES, `${file} must not publish`)
  }
})

// release.yml's tag check, run as the workflow runs it, in a throwaway workspace.
function checkTag(version, packages) {
  const lines = read('release.yml').split('\n')
  const start = lines.findIndex(line => line.includes("<<'JS'"))
  const end = lines.findIndex((line, i) => i > start && line.trim() === 'JS')
  assert.ok(start !== -1 && end !== -1, "release.yml's tag check is a <<'JS' heredoc")
  const body = lines.slice(start + 1, end)
  const indent = Math.min(...body.filter(l => l.trim()).map(l => l.match(/^ */)[0].length))

  const root = mkdtempSync(join(tmpdir(), 'release-tag-'))
  try {
    writeFileSync(join(root, 'check.cjs'), body.map(l => l.slice(indent)).join('\n'))
    for (const [dir, manifest] of Object.entries(packages)) {
      mkdirSync(join(root, 'packages', dir), { recursive: true })
      writeFileSync(join(root, 'packages', dir, 'package.json'), JSON.stringify(manifest))
    }
    // A folder without a package.json (a stray build directory) is not a package.
    mkdirSync(join(root, 'packages', 'stray'), { recursive: true })
    const run = spawnSync(process.execPath, ['check.cjs', version], { cwd: root, encoding: 'utf8' })
    return { status: run.status, output: run.stdout + run.stderr }
  } finally {
    rmSync(root, { recursive: true, force: true })
  }
}

test("the tag check passes when every public package has the tag's version", () => {
  const { status } = checkTag('1.0.0', {
    ember: { name: '@ember-lattice/ember', version: '1.0.0' },
    core: { name: '@ember-lattice/core', version: '1.0.0' },
    // Private packages are never published, so their version doesn't matter.
    parity: { name: 'parity', version: '0.0.0', private: true },
  })
  assert.equal(status, 0)
})

test('the tag check names every public package whose version differs', () => {
  const { status, output } = checkTag('1.1.0', {
    ember: { name: '@ember-lattice/ember', version: '1.1.0' },
    core: { name: '@ember-lattice/core', version: '1.0.0' },
    virtual: { name: '@ember-lattice/virtual', version: '1.0.0' },
  })
  assert.equal(status, 1)
  assert.match(output, /::error::@ember-lattice\/core is 1\.0\.0, tag is v1\.1\.0/)
  assert.match(output, /::error::@ember-lattice\/virtual is 1\.0\.0, tag is v1\.1\.0/)
  assert.doesNotMatch(output, /@ember-lattice\/ember is/)
})

test('the tag check compares prerelease versions exactly', () => {
  const packages = { ember: { name: '@ember-lattice/ember', version: '1.1.0-next.0' } }
  assert.equal(checkTag('1.1.0-next.0', packages).status, 0)
  assert.equal(checkTag('1.1.0', packages).status, 1)
})

test('ci.yml runs each gate on Node 24.11.1, and the Ember suite on 6.12 too', () => {
  const source = uncommented(read('ci.yml'))
  for (const gate of ['format:check', 'lint', 'typecheck', 'build', 'test', 'test:ember']) {
    assert.match(source, new RegExp(`run: pnpm ${gate}$`, 'm'), `ci.yml runs pnpm ${gate}`)
  }
  assert.match(source, /node --test bench\/\*\.test\.mjs/)
  const versions = [...source.matchAll(/node-version: (.+)$/gm)].map(match => match[1])
  assert.ok(versions.length > 0)
  assert.ok(
    versions.every(version => version === '24.11.1'),
    versions.join(', '),
  )
  assert.match(source, /ember: \['7\.3', '6\.12'\]/)
  assert.match(source, /s\/\^overrides:\$\/&\\n {2}ember-source: ~\$\{\{ matrix\.ember \}\}\.0\//)
})

test('ci.yml pins every action by commit SHA, with the version in a comment', () => {
  const uses = [...read('ci.yml').matchAll(/uses: (.+)$/gm)].map(match => match[1])
  assert.ok(uses.length > 0)
  for (const use of uses) assert.match(use, /^[\w-]+\/[\w-]+@[0-9a-f]{40} # v\d/, use)
})

// The three Postgres jobs use one service. The tests skip when the server does not answer, so
// each job first proves that the server answers.
const POSTGRES = /services:\n {6}postgres:\n {8}image: postgres:17\n/

test('ci.yml runs the Node server tests on a Postgres service', () => {
  const pg = job(read('ci.yml'), 'postgres')
  assert.match(pg, POSTGRES)
  assert.match(pg, /POSTGRES_HOST_AUTH_METHOD: trust/)
  assert.match(pg, /LATTICE_TEST_PG_URL: postgres:\/\/postgres@localhost:5432\/postgres/)
  assert.match(pg, /run: psql -c 'select 1'/)
  assert.match(pg, /run: pnpm vitest run packages\/server$/m)
})

test('ci.yml runs the Ruby gem checks on Postgres, with the full repository', () => {
  const ruby = job(read('ci.yml'), 'ruby')
  assert.match(ruby, POSTGRES)
  assert.match(ruby, /uses: ruby\/setup-ruby@/)
  assert.match(ruby, /working-directory: ruby\/lattice-grid/)
  assert.match(ruby, /LATTICE_PG: '1'/)
  assert.match(ruby, /PGHOST: localhost/)
  assert.match(ruby, /PGUSER: postgres/)
  assert.match(ruby, /bundle exec rspec/)
  assert.match(ruby, /run: bundle exec rubocop$/m)
  assert.match(ruby, /run: gem build lattice-grid\.gemspec$/m)
  // The specs read packages/protocol/conformance/cases.v1.json.
  assert.doesNotMatch(ruby, /sparse-checkout/)
})

const WASM_DOWNLOAD =
  /uses: actions\/download-artifact@.*\n {8}with:\n {10}name: ironcalc-wasi\n {10}path: wasm\/ironcalc-wasi\/target\/wasm32-wasip1\/release\n/

// ADR 0020: the .wasm is not in git. One job builds it, and the Ruby and Python jobs test and
// pack that file.
test('ci.yml builds the IronCalc WASI module, with a cache by Cargo.lock', () => {
  const wasm = job(read('ci.yml'), 'wasm')
  assert.match(wasm, /working-directory: wasm\/ironcalc-wasi/)
  assert.match(wasm, /uses: actions\/cache@/)
  assert.match(wasm, /key: .*\$\{\{ hashFiles\('wasm\/ironcalc-wasi\/Cargo\.lock'\) \}\}/)
  assert.match(wasm, /run: rustup toolchain install$/m)
  assert.match(wasm, /run: cargo test --locked$/m)
  assert.match(wasm, /run: cargo build --locked --release --target wasm32-wasip1$/m)
  assert.match(wasm, /uses: actions\/upload-artifact@/)
  assert.match(
    wasm,
    /path: wasm\/ironcalc-wasi\/target\/wasm32-wasip1\/release\/ironcalc_wasi\.wasm/,
  )
})

test('ci.yml gives the built module to the Ruby and Python jobs, and packs it', () => {
  const ci = read('ci.yml')
  for (const name of ['ruby', 'python', 'python-postgres']) {
    const j = job(ci, name)
    assert.match(j, /needs: wasm$/m, name)
    assert.match(j, WASM_DOWNLOAD, name)
  }
  const wasmFile =
    '\\.\\.\\/\\.\\.\\/wasm\\/ironcalc-wasi\\/target\\/wasm32-wasip1\\/release\\/ironcalc_wasi\\.wasm'
  const ruby = job(ci, 'ruby')
  assert.match(ruby, new RegExp(`run: mkdir -p wasm && cp ${wasmFile} wasm\\/\\n.*run: gem build`))
  const python = job(ci, 'python')
  assert.match(
    python,
    new RegExp(
      `run: cp ${wasmFile} src\\/lattice_grid\\/collab\\/ironcalc\\.wasm\\n.*run: python -m build`,
    ),
  )
  for (const name of ['python', 'python-postgres']) {
    assert.match(job(ci, name), /pip install -e '\.\[collab\]'/, name)
  }
})

const PYTHON_CHECKS = [
  /run: ruff check$/m,
  /run: ruff format --check$/m,
  /run: mypy$/m,
  /pytest/,
  /run: python -m build$/m,
]

test('ci.yml runs the Python checks on 3.11 to 3.13 with SQLite', () => {
  const py = job(read('ci.yml'), 'python')
  assert.match(py, /python: \['3\.11', '3\.12', '3\.13'\]/)
  assert.match(py, /uses: actions\/setup-python@/)
  assert.match(py, /working-directory: python\/lattice-grid/)
  for (const check of PYTHON_CHECKS) assert.match(py, check)
  assert.doesNotMatch(py, /services:/)
})

test('ci.yml runs the Python tests on Postgres with an en_US.UTF-8 locale', () => {
  const py = job(read('ci.yml'), 'python-postgres')
  assert.match(py, POSTGRES)
  assert.match(py, /POSTGRES_INITDB_ARGS: --locale=en_US\.UTF-8/)
  assert.match(
    py,
    /LATTICE_TEST_POSTGRES_URL: postgresql\+psycopg:\/\/postgres@localhost:5432\/lattice_test_py/,
  )
  assert.match(py, /run: psql -c 'select 1'/)
  assert.match(py, /pytest/)
})

test('ci.yml runs the cross-browser checks in Chromium, Firefox and WebKit', () => {
  const browsers = job(read('ci.yml'), 'browsers')
  assert.match(browsers, /browser: \[chromium, firefox, webkit\]/)
  assert.match(
    browsers,
    /run: pnpm exec playwright install --with-deps \$\{\{ matrix\.browser \}\}$/m,
  )
  assert.match(browsers, /run: pnpm --filter @ember-lattice\/theme build$/m)
  assert.match(browsers, /BROWSERS: \$\{\{ matrix\.browser \}\}/)
  assert.match(browsers, /run: node --test scripts\/browser-checks\.mjs$/m)
})

test('pages.yml builds the guide, the stories and the Joinery tokens, then checks the links', () => {
  const source = read('pages.yml')
  const deploy = job(source, 'deploy')
  const runs = [...deploy.matchAll(/^ {6}- run: (.+)$/gm)].map(match => match[1])
  assert.deepEqual(runs, [
    'pnpm install --frozen-lockfile',
    'pnpm build',
    'pnpm guide:build',
    'pnpm site:build',
    'pnpm site:check',
  ])
  // The link check runs before the upload, so a broken site never deploys.
  assert.ok(deploy.indexOf('pnpm site:check') < deploy.indexOf('upload-pages-artifact'))
  assert.match(deploy, /path: docs\/site$/m)
  const paths = block(source, 'on')
  const watched = ['docs/site/**', 'docs-app/**', 'test-app/**', 'scripts/site-*.mjs']
  // The skillsaw knowledge base: site:build copies it into docs/site/docs.
  watched.push('docs/adr/**', 'docs/prd/**', 'docs/index.html')
  for (const path of watched) {
    assert.ok(paths.includes(`- '${path}'`), path)
  }
})

test('site:build puts the Jig stories in docs/site/stories and the knowledge base in docs/site/docs, and git ignores the built parts', () => {
  const root = join(dirname(fileURLToPath(import.meta.url)), '..')
  const { scripts } = JSON.parse(readFileSync(join(root, 'package.json'), 'utf8'))
  assert.equal(scripts['stories:build'], 'pnpm --filter test-app build:jig')
  assert.equal(
    scripts['site:build'],
    'pnpm site:css && pnpm stories:build && rm -rf docs/site/stories && cp -R test-app/dist-jig docs/site/stories && pnpm site:docs',
  )
  assert.equal(
    scripts['site:docs'],
    'rm -rf docs/site/docs && mkdir -p docs/site/docs && cp -R docs/adr docs/prd docs/index.html docs/site/docs/',
  )
  assert.equal(scripts['site:css'], 'node scripts/site-css.mjs')
  assert.equal(scripts['site:check'], 'node scripts/site-links.mjs')
  const gitignore = readFileSync(join(root, '.gitignore'), 'utf8')
  const prettierignore = readFileSync(join(root, '.prettierignore'), 'utf8')
  for (const dir of [
    'docs/site/stories/',
    'docs/site/joinery/',
    'docs/site/guide/',
    'docs/site/docs/',
  ]) {
    assert.match(gitignore, new RegExp(`^${dir}$`, 'm'), `.gitignore: ${dir}`)
    assert.match(prettierignore, new RegExp(`^${dir}$`, 'm'), `.prettierignore: ${dir}`)
  }
})
