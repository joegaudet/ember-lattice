import { createRequire } from 'node:module'
import { dirname, join } from 'node:path'
import { defineConfig } from 'vitest/config'
import { babel } from '@rollup/plugin-babel'
import { buildMacros } from '@embroider/macros/babel'

// Vitest runs the plain TypeScript packages, and the engine and virtual tests that need no
// DOM render. Glimmer tracking runs headless in Node (spike S1), so the aliases point the
// Glimmer modules at the ember-source build. Render tests run in QUnit, in `test-app`.
const require = createRequire(join(import.meta.dirname, 'packages/core/package.json'))
// `isDevelopingApp()` and the other macros fold at build time in the app. Here they act as
// in a development build.
const macros = buildMacros({
  dir: import.meta.dirname,
  configure: config => config.enablePackageDevelopment(import.meta.dirname),
})
const ember = join(dirname(require.resolve('ember-source/package.json')), 'dist/dev/packages')

export default defineConfig({
  resolve: {
    alias: [
      {
        find: /^@glimmer\/tracking\/primitives\/cache$/,
        replacement: `${ember}/@glimmer/tracking/primitives/cache/index.js`,
      },
      { find: /^@glimmer\/tracking$/, replacement: `${ember}/@glimmer/tracking/index.js` },
      { find: /^@glimmer\/validator$/, replacement: `${ember}/@glimmer/validator/index.js` },
      { find: /^@ember\/destroyable$/, replacement: `${ember}/@ember/destroyable/index.js` },
    ],
  },
  plugins: [
    // The same decorator transform as the addon build, so `@tracked` works the same way.
    // `enforce: 'pre'` runs Babel before Vite's own TypeScript transform. Without it, Vite
    // compiles `@tracked` in `src` as a legacy decorator first, and the field does not react.
    {
      ...babel({
        babelHelpers: 'bundled',
        extensions: ['.ts'],
        include: [
          'packages/core/**',
          'packages/virtual/**',
          'packages/data/**',
          'packages/editing/**',
          'packages/sheet/**',
          'packages/collab/**',
          'packages/state/**',
        ],
        plugins: [
          [
            '@babel/plugin-transform-typescript',
            { allowDeclareFields: true, onlyRemoveTypeImports: true },
          ],
          ['module:decorator-transforms', { runtime: { import: 'decorator-transforms/runtime' } }],
          ...macros.babelMacros,
        ],
      }),
      enforce: 'pre',
    },
  ],
  test: {
    include: ['packages/*/tests/**/*.test.ts'],
  },
})
