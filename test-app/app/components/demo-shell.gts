// The frame of the demo pages: a header with the links to each demo and a dark mode switch, on
// the Joinery tokens. The routes render in its block.
import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { LinkTo } from '@ember/routing'
import { Label, Separator, Switch, asButton } from '@ember-joinery/ember'

const PAGES = [
  { route: 'grid', label: 'Grid' },
  { route: 'ui', label: 'Grid UI' },
  { route: 'editing', label: 'Editing' },
  { route: 'sheet', label: 'Sheet' },
  { route: 'bench', label: 'Bench' },
]

export default class DemoShell extends Component<{ Blocks: { default: [] } }> {
  @tracked dark = document.documentElement.classList.contains('dark')

  setDark = (dark: boolean) => {
    this.dark = dark
    document.documentElement.classList.toggle('dark', dark)
  }

  <template>
    <div class="demo-shell">
      <header class="demo-shell-header">
        <h1 class="demo-shell-title">Lattice test app</h1>
        <nav aria-label="Demos" class="demo-shell-nav">
          {{#each PAGES as |page|}}
            <LinkTo @route={{page.route}} {{asButton variant="ghost" size="sm"}}>
              {{page.label}}
            </LinkTo>
          {{/each}}
        </nav>
        <Separator @orientation="vertical" class="demo-shell-rule" />
        <div class="demo-shell-theme">
          <Switch id="demo-dark-mode" @checked={{this.dark}} @onCheckedChange={{this.setDark}} />
          <Label for="demo-dark-mode">Dark mode</Label>
        </div>
      </header>
      <main class="demo-shell-main">
        {{yield}}
      </main>
    </div>
  </template>
}
