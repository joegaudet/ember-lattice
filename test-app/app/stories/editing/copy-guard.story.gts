// A copy that cannot be wrong (ADR 0028): Ctrl+A and Ctrl+C over rows that are not loaded is
// refused. The grid announces the reason, asks the row model to load the rows, and a second copy
// gives all the rows. The copy limit control sets @copyLimit.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { Badge } from '@ember-joinery/ember'
import { LatticeGrid } from '@ember-lattice/ember'
import type { CopyRefusal } from '@ember-lattice/ember'
import { InfiniteRowModel, arrayDataSource } from '@ember-lattice/data'
import { createStoryActions, createStoryProps } from '@jig-ts/ember'
import type { PlayContext } from '@jig-ts/ember'
import { keyOn, until } from '../play.ts'
import Surface from '../surface.gts'
import { delayedSource } from '../data/fixtures.ts'
import { makeServerRangeTable, people, peopleAllowList } from 'test-app/data/fixtures'
import { cell, clipboard, expect } from './helpers.ts'

class CopyGuardGrid extends Component<{
  Args: { label: string; copyLimit: number; onCopyRefused: (reason: CopyRefusal) => unknown }
}> {
  table = makeServerRangeTable()
  model = new InfiniteRowModel({
    source: delayedSource(arrayDataSource(people(300), peopleAllowList), () => 150),
    table: this.table,
    blockSize: 50,
  })
  @tracked refusal: CopyRefusal | null = null

  onCopyRefused = (reason: CopyRefusal) => {
    this.refusal = reason
    this.args.onCopyRefused(reason)
  }

  <template>
    <Surface @caption="Press Ctrl+A, then Ctrl+C. The first copy is refused while rows load.">
      <:toolbar>
        <Badge @variant="outline" role="status" data-test-refusal>
          {{if this.refusal this.refusal "No refusal"}}
        </Badge>
      </:toolbar>
      <:default>
        <div style="block-size: 300px">
          <LatticeGrid
            @table={{this.table}}
            @rowModel={{this.model}}
            @label={{@label}}
            @rowHeight={{32}}
            @copyLimit={{@copyLimit}}
            @onCopyRefused={{this.onCopyRefused}}
          />
        </div>
      </:default>
    </Surface>
  </template>
}

export const story = {
  name: 'Lattice/Editing/Copy guard',
  props: createStoryProps({
    label: { type: 'string', label: 'Label', defaultValue: 'People' },
    copyLimit: { type: 'number', label: 'Copy limit (cells)', defaultValue: 100000, min: 1 },
  }),
  actions: createStoryActions({
    onCopyRefused: (reason: CopyRefusal) => `refused: ${reason}`,
  }),
  play: async ({ element, step }: PlayContext) => {
    await step('Ctrl+A and a copy over rows that are not loaded is refused', async () => {
      await until(() => cell(element, 0, 'name').textContent?.trim() === 'Person 0', 'Person 0')
      const name = cell(element, 0, 'name')
      name.focus()
      await keyOn(name, 'a', { ctrlKey: true })
      const { event } = await clipboard('copy')
      expect(event.defaultPrevented, false, 'the grid writes nothing')
      await until(
        () => element.querySelector('[data-test-refusal]')?.textContent?.trim() === 'notLoaded',
        'the refusal shows',
      )
    })
    await step('the rows load, and a second copy gives all 300 rows', async () => {
      let lines = 0
      for (let i = 0; i < 100 && lines !== 300; i++) {
        const { data } = await clipboard('copy')
        lines = data.getData('text/plain').split('\n').length
        if (lines !== 300) await new Promise(resolve => setTimeout(resolve, 50))
      }
      expect(lines, 300, 'the lines of a copy after the load')
    })
  },
}

export const template = <template>
  <CopyGuardGrid
    @label={{story.props.label}}
    @copyLimit={{story.props.copyLimit}}
    @onCopyRefused={{story.actions.onCopyRefused}}
  />
</template>
