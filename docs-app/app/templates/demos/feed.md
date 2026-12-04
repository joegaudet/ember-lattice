# Feed

A feed of 10,000 posts that opens in the middle, at post 5,000. Scroll down to load older
posts. Scroll up to load newer posts. The list keeps your place when posts load above you.

<Example @name="demos-feed" @title="Two-way load" @fullWidth={{true}} />

## How it works

The list has the `feed` role, so each post is an article. Page Down and Page Up move between
posts. `@onLoadMore` and `@onLoadPrevious` load a page at each end.

```hbs
<LatticeList
  @items={{this.posts}}
  @role='feed'
  @onLoadMore={{this.loadOlder}}
  @onLoadPrevious={{this.loadNewer}}
/>
```

The server pages with cursors. Each answer has a cursor for each end of the page. `next` is
the cursor for the posts after the page. `prev` is the cursor for the posts before the page. The
page keeps the outer cursors.

```ts
loadOlder = () => this.older && this.page({ after: this.older, limit: PAGE }, 'end')
loadNewer = () => this.newer && this.page({ before: this.newer, limit: PAGE }, 'start')
```

A cursor is opaque: only the server reads it. The server gives the page the first cursor, so
the feed can start in the middle. The server is the protocol code in a Web Worker (ADR 0025).
