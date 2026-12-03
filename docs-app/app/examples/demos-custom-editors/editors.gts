// The cell editors and the cell renderers of the task tracker, made of Joinery components.
// An editor gets `@id`, `@label`, `@value`, `@onChange` and `@invalid` from the grid. It puts
// `@id` on its real input, so the grid moves the focus into it.
import Component from '@glimmer/component'
import type { CustomEditorSignature } from '@ember-lattice/editing'
import type { TOC } from '@ember/component/template-only'
import { Avatar, Badge, Calendar, Combobox, Progress, Rating } from '@ember-joinery/ember'
import type { GridRow, LatticeCellSignature } from '@ember-lattice/ember'
import is from '@sindresorhus/is'
import { OWNERS, STATUSES, TAGS, fromIso, initialsOf, toIso } from './tasks.ts'

/** The args that the grid gives a custom editor. */
type EditorSignature = CustomEditorSignature

/** A combobox. Type to filter; Enter picks the item; Enter again saves. */
const Choice: TOC<{
  Args: Pick<EditorSignature['Args'], 'id' | 'label' | 'value' | 'onChange' | 'invalid'> & {
    items: readonly string[]
  }
}> = <template>
  <Combobox
    @items={{@items}}
    @value={{@value}}
    @onValueChange={{@onChange}}
    @autoHighlight={{true}}
    as |c|
  >
    <c.Input
      id={{@id}}
      aria-label={{@label}}
      aria-invalid={{if @invalid 'true'}}
      @showTrigger={{false}}
    />
    <c.Content>
      <c.Empty>No match</c.Empty>
      <c.List as |item|>
        <c.Item @value={{item}}>{{item}}</c.Item>
      </c.List>
    </c.Content>
  </Combobox>
</template>

export const StatusEditor: TOC<EditorSignature> = <template>
  <Choice
    @items={{STATUSES}}
    @id={{@id}}
    @label={{@label}}
    @value={{@value}}
    @onChange={{@onChange}}
    @invalid={{@invalid}}
  />
</template>

export const OwnerEditor: TOC<EditorSignature> = <template>
  <Choice
    @items={{OWNERS}}
    @id={{@id}}
    @label={{@label}}
    @value={{@value}}
    @onChange={{@onChange}}
    @invalid={{@invalid}}
  />
</template>

/** A tag input with chips. Backspace removes the last tag. Use it as a popup editor. */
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
        <c.Chip @value={{tag}} @removeLabel='Remove {{tag}}'>{{tag}}</c.Chip>
      {{/each}}
      <c.ChipsInput id={{@id}} aria-label={{@label}} placeholder='Add a tag' />
    </c.Chips>
    <c.Content @anchor={{c.chipsElement}}>
      <c.Empty>No tag</c.Empty>
      <c.List as |item|>
        <c.Item @value={{item}}>{{item}}</c.Item>
      </c.List>
    </c.Content>
  </Combobox>
</template>

/** A star rating: native radios, so the arrow keys change the value. */
export const PriorityEditor: TOC<EditorSignature> = <template>
  <Rating
    id={{@id}}
    aria-label={{@label}}
    @value={{asNumber @value}}
    @onValueChange={{@onChange}}
  />
</template>

/** A date picker in a popup editor. The value is a `yyyy-MM-dd` text. */
export class DueEditor extends Component<EditorSignature> {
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
      @mode='single'
      @value={{this.date}}
      @defaultMonth={{this.date}}
      @onValueChange={{this.pick}}
    />
  </template>
}

export const StatusCell: TOC<LatticeCellSignature> = <template>
  <Badge @variant={{statusVariant @value}}>{{asText @value}}</Badge>
</template>

export const OwnerCell: TOC<LatticeCellSignature> = <template>
  <span class='task-owner'>
    <Avatar @size='sm' as |a|>
      <a.Fallback>{{initialsOf @value}}</a.Fallback>
    </Avatar>
    {{asText @value}}
  </span>
</template>

export const TagsCell: TOC<LatticeCellSignature> = <template>
  <span class='task-tags'>
    {{#each (asList @value) as |tag|}}
      <Badge @variant='outline'>{{tag}}</Badge>
    {{/each}}
  </span>
</template>

export const PriorityCell: TOC<LatticeCellSignature> = <template>
  <Rating @value={{asNumber @value}} @interactive={{false}} @size='sm' />
</template>

export const ProgressCell: TOC<LatticeCellSignature> = <template>
  <span class='task-progress'>
    <Progress @value={{asNumber @value}} aria-label='{{titleOf @row}}: done' />
    <span>{{asText @value}}%</span>
  </span>
</template>

function asList(value: unknown): readonly string[] {
  return is.array(value) ? value.filter(is.string) : []
}

function titleOf(row: GridRow) {
  return String(row.getValue('title'))
}

function asText(value: unknown): string {
  return is.string(value) || is.number(value) ? String(value) : ''
}

function asNumber(value: unknown): number {
  return is.number(value) ? value : 0
}

function statusVariant(value: unknown) {
  if (value === 'Done') return 'secondary'
  if (value === 'Blocked') return 'destructive'
  return value === 'Doing' ? 'default' : 'outline'
}
