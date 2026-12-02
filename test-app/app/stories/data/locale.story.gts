// The locale of LatticeGrid (ADR 0024): `@locale` sets the number format of the column type
// and of the numbers in the text, and `@localeText` replaces the strings (the aria-labels and
// the live-region text). The Locale control swaps both.
import { LatticeGrid } from '@ember-lattice/ember'
import { constructTable } from '@ember-lattice/core'
import type { ColumnDef, LatticeLocaleTextOverride } from '@ember-lattice/core'
import { createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { query, until } from '../play.ts'
import Surface from '../surface.gts'
import { features } from 'test-app/grid/fixtures'

interface Line {
  id: number
  item: string
  qty: number
}

// A stand-in for the number type of @ember-lattice/column-types: it formats in its locale.
const numberType = {
  name: 'number',
  format: (value: unknown, locale?: string) => new Intl.NumberFormat(locale).format(Number(value)),
  parse: (text: string) => Number(text),
}

const columns: Array<ColumnDef<typeof features, Line>> = [
  { id: 'item', header: 'Item', accessorKey: 'item', size: 160 },
  {
    id: 'qty',
    header: 'Quantity',
    accessorKey: 'qty',
    size: 140,
    meta: { columnType: numberType },
  },
]

const table = constructTable({
  features,
  columns,
  data: Array.from({ length: 1200 }, (_, i) => ({ id: i, item: `Part ${i}`, qty: 1500.5 + i })),
  getRowId: (line: Line) => String(line.id),
})

const TEXT: Record<string, LatticeLocaleTextOverride | undefined> = {
  'en-US': undefined,
  'de-DE': {
    'grid.resizeColumn': '{column} anpassen',
    'grid.sortedAscending': 'Sortiert nach {column}, aufsteigend',
    'grid.sortedDescending': 'Sortiert nach {column}, absteigend',
    'grid.rowCount.one': '{count} Zeile',
    'grid.rowCount.other': '{count} Zeilen',
  },
  'fr-FR': {
    'grid.resizeColumn': 'Redimensionner {column}',
    'grid.sortedAscending': 'Trié par {column}, croissant',
    'grid.sortedDescending': 'Trié par {column}, décroissant',
    'grid.rowCount.one': '{count} ligne',
    'grid.rowCount.other': '{count} lignes',
  },
}

const textFor = (locale: string) => TEXT[locale]

export const story = {
  name: 'Lattice/Data/Locale',
  props: createStoryProps({
    locale: {
      type: 'select',
      label: 'Locale',
      defaultValue: 'en-US',
      options: ['en-US', 'de-DE', 'fr-FR'],
    },
  }),
  play: async ({ element, step }: PlayContext) => {
    const qty = () => element.querySelector('.lt-body [data-column-id="qty"]')?.textContent?.trim()
    const handle = () =>
      query(element, '.lt-header-cell[data-column-id="qty"] .lt-resize-handle').getAttribute(
        'aria-label',
      )
    const count = () => query(element, '[data-live="count"]').textContent?.trim()
    await step('en-US: English strings and English numbers', async () => {
      await until(() => qty() === '1,500.5' && count() === '1,200 rows', 'en-US')
      if (handle() !== 'Resize Quantity') throw new Error(`the label is ${handle()}`)
    })
    try {
      await step('de-DE: German strings and German numbers', async () => {
        story.props.locale = 'de-DE'
        await until(() => qty() === '1.500,5' && count() === '1.200 Zeilen', 'de-DE')
        if (handle() !== 'Quantity anpassen') throw new Error(`the label is ${handle()}`)
      })
    } finally {
      // The props are shared between renders, so the next render starts in English.
      story.props.locale = 'en-US'
    }
    await until(() => qty() === '1,500.5', 'back to en-US')
  },
}

export const template = <template>
  <Surface
    @title="Locale"
    @caption="Pick a locale in the controls. The numbers, the aria-labels and the announcements change."
  >
    <div style="block-size: 360px">
      <LatticeGrid
        @table={{table}}
        @label="Parts"
        @rowHeight={{32}}
        @locale={{story.props.locale}}
        @localeText={{textFor story.props.locale}}
      />
    </div>
  </Surface>
</template>
