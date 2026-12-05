// Custom cell editors and cell renderers made of Joinery components, for the editing tests. Each
// editor gets the args of the grid (`@id`, `@label`, `@value`, `@onChange`, `@invalid`) and puts
// `@id` on its real input, so the grid can move the focus into it.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import type { CustomEditorSignature } from '@ember-lattice/editing'
import type { TOC } from '@ember/component/template-only'
import { Badge, Calendar, Combobox, Progress, Rating } from '@ember-joinery/ember'
import type { GridRow, LatticeCellSignature } from '@ember-lattice/ember'
import is from '@sindresorhus/is'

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

/** The ID of a task, for `@getRowId`. */
export const taskId = (task: Task) => task.id

/**
 * The tasks of a template-form grid with `<TaskColumns>`, for `@data`. `onCellEdit` writes the
 * value into a new list, or first waits for the promise of `holdSaves`.
 */
export class EditableTasks {
  @tracked rows: Task[] = tasks()
  private hold: Promise<unknown> | undefined

  onCellEdit = async (row: GridRow, columnId: string, value: unknown) => {
    await this.hold
    this.rows = this.rows.map(task => (task.id === row.id ? { ...task, [columnId]: value } : task))
  }

  /** Saves wait for the promise: the cells show the optimistic value until then. */
  holdSaves = (until: Promise<unknown>) => {
    this.hold = until
  }
}
