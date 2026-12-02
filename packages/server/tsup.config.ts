import { defineConfig } from 'tsup'

// JS only: `tsc --build` writes the declarations next to it.
export default defineConfig({
  // `collab/index` is the `./collab` subpath: the doc server with no SQL, for a browser bundle.
  entry: { index: 'src/index.ts', 'collab/index': 'src/collab/index.ts' },
  // ESM only: every target loads it, Node 22 included (`require(esm)`).
  format: ['esm'],
  target: 'es2022',
  dts: false,
  sourcemap: true,
  clean: false,
  treeshake: true,
})
