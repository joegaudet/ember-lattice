// The theme presets (`@ember-lattice/theme`) as stories: each preset in light and dark, LTR and
// RTL. One story for each preset and mode, so that `jig-snapshot` takes a screenshot of each.
// Jig takes one story from each module, so this file makes the story modules from a list.
// High contrast is forced colors (`@media (forced-colors: active)`): a story cannot turn it on,
// so packages/theme/tests-browser covers it with Playwright.
import type { PlayContext } from '@jig-ts/ember'
import { LatticeGrid, selectionColumn } from '@ember-lattice/ember'
import { query, until } from '../play.ts'
import { makeTable } from 'test-app/grid/fixtures'

interface Preset {
  name: string
  density: 'compact' | 'normal' | 'comfortable'
  borders: 'none' | 'rows' | 'cells'
  zebra?: true
  sheet?: true
}

const PRESETS: Preset[] = [
  { name: 'Density compact', density: 'compact', borders: 'rows' },
  { name: 'Density normal', density: 'normal', borders: 'rows' },
  { name: 'Density comfortable', density: 'comfortable', borders: 'rows' },
  { name: 'Borders none', density: 'normal', borders: 'none' },
  { name: 'Borders rows', density: 'normal', borders: 'rows' },
  { name: 'Borders cells', density: 'normal', borders: 'cells' },
  { name: 'Zebra', density: 'normal', borders: 'rows', zebra: true },
  { name: 'Sheet', density: 'normal', borders: 'cells', sheet: true },
]

const MODES = [
  { name: 'Light LTR', dark: false, dir: 'ltr' },
  { name: 'Light RTL', dark: false, dir: 'rtl' },
  { name: 'Dark LTR', dark: true, dir: 'ltr' },
  { name: 'Dark RTL', dark: true, dir: 'rtl' },
] as const

const ROW_HEIGHT = { compact: 28, normal: 32, comfortable: 40 }

function presetStory(preset: Preset, mode: (typeof MODES)[number]) {
  const table = makeTable({
    rowCount: 40,
    colCount: 6,
    before: [selectionColumn()],
    pinning: { start: ['__lattice_select'], end: [] },
    groups: [{ header: 'Order', size: 3 }],
  })
  table.getRowModel().rows[1]?.toggleSelected(true)
  const theme = mode.dark ? 'dark' : ''
  const sheet = preset.sheet ? 'sheet' : null
  const zebra = preset.zebra ? '' : null
  const story = {
    name: `Lattice/Presets/${preset.name}/${mode.name}`,
    play: async ({ element, step }: PlayContext) => {
      await step(`the grid has the ${preset.name} preset, ${mode.name}`, async () => {
        const grid = query(element, '.lt-grid')
        const seen = () =>
          [
            grid.dataset['ltDensity'],
            grid.dataset['ltBorders'],
            getComputedStyle(grid).direction,
            query(element, '.lt-body .lt-row').offsetHeight,
          ].join(' ')
        const want = [preset.density, preset.borders, mode.dir, ROW_HEIGHT[preset.density]].join(
          ' ',
        )
        await until(() => seen() === want, `"${want}", not "${seen()}"`)
      })
    },
  }
  const template = <template>
    {{! A theme wrapper, as an app has on <html>: Joinery puts its dark tokens on .dark. }}
    <div
      class={{theme}}
      style="background: var(--background); color: var(--foreground); padding: 1rem; block-size: 360px"
    >
      <LatticeGrid
        @table={{table}}
        @label="Orders"
        @density={{preset.density}}
        data-lt-borders={{preset.borders}}
        data-lt-zebra={{zebra}}
        data-lt-preset={{sheet}}
        dir={{mode.dir}}
      />
    </div>
  </template>
  return { story, template }
}

/** The preset stories, by a name in the form of a file name, as `import.meta.glob` gives. */
export const presetStories: Record<string, unknown> = Object.fromEntries(
  PRESETS.flatMap(preset =>
    MODES.map(mode => [`presets/${preset.name}/${mode.name}.story`, presetStory(preset, mode)]),
  ),
)
