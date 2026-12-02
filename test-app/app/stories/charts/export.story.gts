// @ember-lattice/export in the browser: "Export CSV" reads the table into the export model with
// `fromTable`, writes it with `toCsv`, and shows the text. The story does not call `download`, so
// no file saves; an app gives the same text to `download(blob, 'sales.csv')`.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { on } from '@ember/modifier'
import { Button } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import { fromTable, toCsv } from '@ember-lattice/export'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { click, query, until } from '../play.ts'
import { makeSalesTable } from 'test-app/charts/fixtures'
import { expect } from '../editing/helpers.ts'
import Surface, { Toolbar } from '../surface.gts'

const DELIMITERS = { comma: ',', semicolon: ';', tab: '\t' }
type Delimiter = keyof typeof DELIMITERS

interface Args {
  delimiter: Delimiter
  onExport: (csv: string) => unknown
}

class ExportDemo extends Component<{ Args: Args }> {
  table = makeSalesTable()
  @tracked csv = ''

  exportCsv = () => {
    this.csv = toCsv(fromTable(this.table), {
      eol: '\n',
      delimiter: DELIMITERS[this.args.delimiter],
    })
    this.args.onExport(this.csv)
  }

  <template>
    <Surface @caption="Export the rows as CSV. The text shows here, in place of a file download.">
      <Toolbar>
        <Button @size="sm" data-export-csv {{on "click" this.exportCsv}}>Export CSV</Button>
      </Toolbar>
      <div style="block-size: 200px">
        <LatticeGrid @table={{this.table}} @label="Sales" @rowHeight={{32}} />
      </div>
      {{#if this.csv}}
        <pre
          data-csv
          style="margin: 0; padding: 12px; border: 1px solid var(--border); border-radius: var(--radius, 6px); background: var(--muted); color: var(--foreground); font-family: var(--font-mono, monospace); font-size: 0.8125rem"
        >{{this.csv}}</pre>
      {{/if}}
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Charts/Export',
  props: createStoryProps({
    delimiter: {
      type: 'select',
      label: 'Delimiter',
      defaultValue: 'comma',
      options: ['comma', 'semicolon', 'tab'],
    },
  }),
  actions: createStoryActions({
    onExport: (csv: string) => `export ${csv.split('\n').length} lines`,
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('Export CSV writes the header and the rows', async () => {
      await click(query(element, '[data-export-csv]'))
      await until(() => element.querySelector('[data-csv]') !== null, 'the CSV shows')
      const lines = query(element, '[data-csv]').textContent?.split('\n') ?? []
      expect(
        lines.slice(0, 3),
        ['Month,Sales,Cost,Trend', `Jan,186,80,"1,5,3,9,5"`, `Feb,305,200,"'-2,4,0"`],
        'the CSV lines',
      )
    })
  },
}

export const template = <template>
  <ExportDemo @delimiter={{story.props.delimiter}} @onExport={{story.actions.onExport}} />
</template>
