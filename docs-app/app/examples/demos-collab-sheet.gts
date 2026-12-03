import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import { Badge, Button, Card, Spinner } from '@ember-joinery/ember'
import { Workbook } from '@ember-lattice/sheet'
import { LatticeSheet, sheetCellEdit } from '@ember-lattice/sheet/surface'
import { EditController } from '@ember-lattice/editing'
import { CollabSession, toDoc } from '@ember-lattice/collab'
import type { CollabDoc } from '@ember-lattice/collab'
import { createWorkerEngine } from '@ember-lattice/formula-ironcalc'
import { budget } from './demos/budget.ts'
import { openLink, type LinkMode } from './demos/collab-link.ts'

const NAMES = ['Ada', 'Grace', 'Alan', 'Katherine', 'Edsger', 'Barbara', 'Donald', 'Margaret']

/** The doc that a page has now: the start of a new server when the fallback leader changes. */
const docOf = (book: Workbook): CollabDoc => (book.sheets.length ? toDoc(book) : budget())

interface Signature {
  Args: {
    /** The shared doc. Default `budget`. */
    docId?: string
    /** The name that the other users see. Default: a random name. */
    name?: string
    /** The accessible name of the sheet. Default `Shared budget`. */
    label?: string
    /** Default: `shared` when the browser has SharedWorker, else `broadcast`. */
    link?: LinkMode
  }
}

/**
 * A shared sheet. Each window has its own view with IronCalc in a worker. The server orders the
 * edits, computes the formulas and sends them, and the cursors, to every window.
 */
export default class CollabSheet extends Component<Signature> {
  @tracked ready = false
  name = this.args.name ?? `${NAMES[Math.floor(Math.random() * NAMES.length)]!} (guest)`
  engineWorker = new Worker(new URL('../../workers/ironcalc.worker.ts', import.meta.url), {
    type: 'module',
  })
  book = new Workbook(createWorkerEngine(this.engineWorker))
  editing = new EditController({ onCellEdit: sheetCellEdit })
  link = openLink({
    mode: this.args.link,
    onMessage: message => this.session.receive(message),
    onRestart: () => {
      this.session.close()
      this.session.open()
    },
    seed: () => docOf(this.book),
  })
  session = new CollabSession({
    doc: this.book,
    transport: this.link,
    docId: this.args.docId ?? 'budget',
    clientId: crypto.randomUUID(),
    name: this.name,
  })

  constructor(owner: unknown, args: Signature['Args']) {
    super(owner as never, args)
    registerDestructor(this, () => {
      this.session.close()
      this.link.close()
      this.engineWorker.terminate()
    })
    this.session.open()
    // The sheet surface reads the session once, so it renders after the first snapshot.
    void this.session.ready.then(() => {
      if (!this.isDestroying) this.ready = true
    })
  }

  get url() {
    return window.location.href
  }

  <template>
    <Card class='demo-shell' as |c|>
      <c.Header>
        <c.Title>Shared budget</c.Title>
        <c.Description>Edit a cell here. Every other window shows the change and your cursor.</c.Description>
        <c.Action>
          <Button
            @as='a'
            @variant='outline'
            @size='sm'
            href={{this.url}}
            target='_blank'
            rel='noopener'
          >
            Open a second window
          </Button>
        </c.Action>
      </c.Header>
      <c.Content>
        <div class='demo-frame demo-frame-tall'>
          {{#if this.ready}}
            <LatticeSheet
              @workbook={{this.book}}
              @label={{if @label @label 'Shared budget'}}
              @editing={{this.editing}}
              @collab={{this.session}}
            />
          {{else}}
            <div class='demo-loading'><Spinner @label='Loading the sheet' />
              Loading the sheet…</div>
          {{/if}}
        </div>
      </c.Content>
      <c.Footer class='demo-meta'>
        <Badge>You are {{this.name}}</Badge>
        <Badge @variant='outline'>Server: {{this.link.mode}} worker</Badge>
      </c.Footer>
    </Card>
  </template>
}
