// Custom cell editors and cell renderers made of Joinery components, for the editing tests. Each
// editor gets the args of the grid (`@id`, `@label`, `@value`, `@onChange`, `@invalid`) and puts
// `@id` on its real input, so the grid can move the focus into it.
import Component from '@glimmer/component'
import type { CustomEditorSignature } from '@ember-lattice/editing'
import type { TOC } from '@ember/component/template-only'
import { Badge, Calendar, Combobox, Progress, Rating } from '@ember-joinery/ember'
import { constructTable } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import type { GridRow, LatticeCellSignature, LatticeColumnMeta } from '@ember-lattice/ember'
import is from '@sindresorhus/is'
import { editFeatures } from './fixtures.ts'

export interface Task {
  id: string
  title: string
  status: string
  tags: string[]
  rating: number
  due: string
  done: number
}

export const TASK_STATUSES = ['To do', 'Doing', 'Done'] as const
export const TAGS = ['bug', 'docs', 'design', 'ops'] as const

/** The args that the grid gives a custom editor. */
type EditorSignature = CustomEditorSignature

/** A combobox of the statuses. Typing filters the list; Enter picks the highlighted item. */
export const StatusEditor: TOC<EditorSignature> = <template>
  <Combobox
    @items={{TASK_STATUSES}}
    @value={{@value}}
    @onValueChange={{@onChange}}
    @autoHighlight={{true}}
    as |c|
  >
    <c.Input
      id={{@id}}
      aria-label={{@label}}
      aria-invalid={{if @invalid "true"}}
      @showTrigger={{false}}
    />
    <c.Content>
      <c.Empty>No status</c.Empty>
      <c.List as |item|>
        <c.Item @value={{item}}>{{item}}</c.Item>
      </c.List>
    </c.Content>
  </Combobox>
</template>

/** A tag input with chips: a multiple combobox. Backspace removes the last chip. */
export const TagsEditor: TOC<EditorSignature> = <template>
  <Combobox
    @items={{TAGS}}
    @multiple={{true}}
    @value={{@value}}
    @onValueChange={{@onChange}}
    @autoHighlight={{true}}
    as |c|
  >
    <c.Chips>
      {{#each (asList @value) as |tag|}}
        <c.Chip @value={{tag}} @removeLabel="Remove {{tag}}">{{tag}}</c.Chip>
      {{/each}}
      <c.ChipsInput id={{@id}} aria-label={{@label}} />
    </c.Chips>
    <c.Content @anchor={{c.chipsElement}}>
      <c.Empty>No tag</c.Empty>
      <c.List as |item|>
        <c.Item @value={{item}}>{{item}}</c.Item>
      </c.List>
    </c.Content>
  </Combobox>
</template>

/** A star rating: native radios. The grid focuses the checked star. */
export const RatingEditor: TOC<EditorSignature> = <template>
  <Rating
    id={{@id}}
    aria-label={{@label}}
    @value={{asNumber @value}}
    @onValueChange={{@onChange}}
  />
</template>

/** A date picker in a popup editor: the value is a `yyyy-MM-dd` text. */
export class DateEditor extends Component<EditorSignature> {
  get date() {
    return is.string(this.args.value) ? fromIso(this.args.value) : undefined
  }

  pick = (value: unknown) => {
    if (is.date(value)) this.args.onChange(toIso(value))
  }

  <template>
    <Calendar
      id={{@id}}
      aria-label={{@label}}
      @mode="single"
      @value={{this.date}}
      @defaultMonth={{this.date}}
      @onValueChange={{this.pick}}
    />
  </template>
}

/** The status as a badge. */
export const StatusCell: TOC<LatticeCellSignature> = <template>
  <Badge @variant={{if (isDone @value) "secondary" "outline"}}>{{asText @value}}</Badge>
</template>

/** The tags as badges. */
export const TagsCell: TOC<LatticeCellSignature> = <template>
  {{#each (asList @value) as |tag|}}
    <Badge @variant="outline">{{tag}}</Badge>
  {{/each}}
</template>

/** The rating as stars that show the value only. */
export const RatingCell: TOC<LatticeCellSignature> = <template>
  <Rating @value={{asNumber @value}} @interactive={{false}} @size="sm" />
</template>

/** The done percent as a progress bar. */
export const ProgressCell: TOC<LatticeCellSignature> = <template>
  <Progress @value={{asNumber @value}} aria-label="Done {{asText @value}}%" />
</template>

function asList(value: unknown): readonly string[] {
  return is.array(value) ? value.filter(is.string) : []
}

function asText(value: unknown): string {
  return is.string(value) || is.number(value) ? String(value) : ''
}

function asNumber(value: unknown): number {
  return is.number(value) ? value : 0
}

function isDone(value: unknown) {
  return value === 'Done'
}

const pad = (n: number) => String(n).padStart(2, '0')
const toIso = (date: Date) =>
  `${date.getFullYear()}-${pad(date.getMonth() + 1)}-${pad(date.getDate())}`
function fromIso(text: string): Date | undefined {
  const [y, m, d] = text.split('-').map(Number)
  return y && m && d ? new Date(y, m - 1, d) : undefined
}

export const tasks = (): Task[] => [
  {
    id: 't0',
    title: 'Write the plan',
    status: 'To do',
    tags: ['docs'],
    rating: 3,
    due: '2026-03-10',
    done: 0,
  },
  {
    id: 't1',
    title: 'Fix the login',
    status: 'Doing',
    tags: ['bug'],
    rating: 4,
    due: '2026-03-12',
    done: 40,
  },
  {
    id: 't2',
    title: 'Ship the site',
    status: 'Done',
    tags: ['ops', 'design'],
    rating: 5,
    due: '2026-03-14',
    done: 100,
  },
]

type Meta = Partial<Record<keyof Task, LatticeColumnMeta>>

/**
 * A task table with a Joinery editor and renderer for each column. `meta` adds column options,
 * for example an `editTrigger`. `onCellEdit` writes the value into the data, or waits for `hold`.
 */
export function makeTaskTable(meta: Meta = {}) {
  let data = tasks()
  // Narrow columns: all six are in the view, so no column is virtual.
  const col = (id: keyof Task, header: string, lattice: LatticeColumnMeta) => ({
    id,
    header,
    accessorKey: id,
    size: 110,
    meta: { lattice: { ...lattice, ...meta[id] } },
  })
  const columns = [
    col('title', 'Title', { editor: 'input' }),
    col('status', 'Status', { editor: StatusEditor, cell: StatusCell }),
    col('tags', 'Tags', { editor: TagsEditor, cell: TagsCell, editMode: 'popup' }),
    col('rating', 'Rating', { editor: RatingEditor, cell: RatingCell }),
    col('due', 'Due', { editor: DateEditor, editMode: 'popup' }),
    col('done', 'Done', { editor: 'number', cell: ProgressCell }),
  ] as Array<ColumnDef<typeof editFeatures, Task>>
  const table = constructTable({
    features: editFeatures,
    columns,
    data,
    getRowId: (task: Task) => task.id,
  })
  let hold: Promise<unknown> | undefined
  const onCellEdit = async (row: GridRow, columnId: string, value: unknown) => {
    await hold
    data = data.map(task => (task.id === row.id ? { ...task, [columnId]: value } : task))
    table.setOptions(old => ({ ...old, data }))
  }
  /** Saves wait for the promise: the cells show the optimistic value until then. */
  const holdSaves = (until: Promise<unknown>) => {
    hold = until
  }
  return { table, onCellEdit, holdSaves, data: () => data }
}
