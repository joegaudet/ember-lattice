import { defineConfig } from 'vite'
import { extensions, classicEmberSupport, ember } from '@embroider/vite'
import { babel } from '@rollup/plugin-babel'

export default defineConfig({
  // The demo build is served from joegaudet.com/ember-lattice/demo/.
  base: process.env.LATTICE_DEMO ? '/ember-lattice/demo/' : '/',
  plugins: [classicEmberSupport(), ember(), babel({ babelHelpers: 'runtime', extensions })],
})
