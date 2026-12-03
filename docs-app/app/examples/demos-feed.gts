import Component from '@glimmer/component'
import { tracked } from '@glimmer/tracking'
import { registerDestructor } from '@ember/destroyable'
import type { CursorRange, RowsRequest } from '@ember-lattice/protocol'
import { Badge, Card, Item } from '@ember-joinery/ember'
import { LatticeList } from '@ember-lattice/ember'
import { POST_ALLOW_LIST, type Post } from './demos/datasets.ts'
import { workerSource } from './demos/worker-source.ts'

const PAGE = 20
const idOf = (post: Post) => String(post.id)

/** Newest first. The server pages with cursors: it gives one for each end of a page. */
const request = (range: CursorRange): RowsRequest => ({
  v: 1,
  range,
  sort: [{ column: 'id', dir: 'desc' }],
  filter: null,
  group: { by: [], keys: [] },
  aggregate: [],
})

interface Signature {
  Args: {
    /** The posts that the worker makes. Default 10,000. */
    posts?: number
  }
}

/** A feed that opens in the middle, and loads older posts below and newer posts above. */
export default class Feed extends Component<Signature> {
  @tracked posts: Post[] = []
  @tracked newer: string | undefined
  @tracked older: string | undefined
  @tracked loads = 0

  source = workerSource<Post>('posts', this.args.posts ?? 10_000, POST_ALLOW_LIST)

  constructor(owner: unknown, args: Signature['Args']) {
    super(owner as never, args)
    registerDestructor(this, () => this.source.terminate())
    void this.source.ready.then(ready => this.page({ after: ready.anchor, limit: PAGE }, 'end'))
  }

  /** Loads one page, and keeps the cursor of the end that it came from. */
  async page(range: CursorRange, edge: 'start' | 'end') {
    const signal = new AbortController().signal
    const response = await this.source.getRows(request(range), signal)
    if (this.isDestroying) return
    this.loads++
    const first = this.posts.length === 0
    if (edge === 'start') this.posts = [...response.rows, ...this.posts]
    else this.posts = [...this.posts, ...response.rows]
    if (edge === 'start' || first) this.newer = response.cursor?.prev
    if (edge === 'end' || first) this.older = response.cursor?.next
  }

  loadOlder = () => this.older && this.page({ after: this.older, limit: PAGE }, 'end')
  loadNewer = () => this.newer && this.page({ before: this.newer, limit: PAGE }, 'start')

  get first() {
    return this.posts[0]?.id ?? '…'
  }

  get last() {
    return this.posts.at(-1)?.id ?? '…'
  }

  <template>
    <Card class='demo-shell' as |c|>
      <c.Header>
        <c.Title>Posts</c.Title>
        <c.Description>10,000 posts. The feed opens at post 5,000.</c.Description>
      </c.Header>
      <c.Content>
        <div class='demo-frame demo-frame-tall'>
          <LatticeList
            @items={{this.posts}}
            @label='Posts'
            @role='feed'
            @getItemId={{idOf}}
            @estimateSize={{76}}
            @onLoadMore={{this.loadOlder}}
            @onLoadPrevious={{this.loadNewer}}
            as |post|
          >
            <Item @variant='outline' @size='sm' class='demo-post' as |i|>
              <i.Content>
                <i.Title>{{post.author}}</i.Title>
                <i.Description>{{post.text}}</i.Description>
              </i.Content>
              <i.Actions><Badge @variant='secondary'>{{post.likes}} likes</Badge></i.Actions>
            </Item>
          </LatticeList>
        </div>
      </c.Content>
      <c.Footer class='demo-meta'>
        <Badge @variant='outline' data-test-feed-status>{{this.loads}}
          pages loaded: posts
          {{this.first}}
          to
          {{this.last}}.</Badge>
      </c.Footer>
    </Card>
  </template>
}
