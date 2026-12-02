# List

`LatticeList` shows a virtual list of items with measured heights. Use it for lists, feeds,
card grids and chats. The list measures each item with a `ResizeObserver`, so an item can change
its height at any time.

<Example @name="surfaces-list" @title="200 orders as cards" @fullWidth={{true}} />

## Arguments

| Argument             | Meaning                                                                 |
| -------------------- | ----------------------------------------------------------------------- |
| `@items`             | The items. Give this or `@table`.                                       |
| `@table`             | A Lattice table. The list shows the rows of its row model.              |
| `@label`             | Required. The accessible name.                                          |
| `@role`              | `list` (default), `feed` or `listbox`.                                  |
| `@getItemId`         | Required with `@items`. For table rows, the default is `row.id`.        |
| `@estimateSize`      | The height in px before the list measures an item. Default: 48.         |
| `@lanes`             | More than 1: masonry. Each item goes to the shortest lane.              |
| `@layout`            | `rows` (default) or `cards`. `cards` gets the lanes from the width.     |
| `@minCardWidth`      | The smallest card width in px for `cards`. Default: 240.                |
| `@anchor`            | `start` (default) or `end`. `end` starts at the bottom and stays there. |
| `@onLoadMore`        | Called when the end comes into range.                                   |
| `@onLoadPrevious`    | Called when the start comes into range.                                 |
| `@selection`         | Listbox only. A `Set` of the selected IDs.                              |
| `@onSelectionChange` | Listbox only. Called with the new `Set`.                                |
| `@localeText`        | Locale text for this list, such as `list.loading`. See Locale.          |

## Roles

- `list`: each item holds its own focusable content, for example a link. The list has no
  keyboard model of its own.
- `feed`: PageDown and PageUp move the focus to the next or the previous article. Mark the
  title of each article with `data-lt-item-title`.
- `listbox`: ArrowUp, ArrowDown, Home and End move the focus. Space selects. Type the start of
  an item's text to go to that item.

## Load in two directions

Give `@onLoadMore` and `@onLoadPrevious` for a feed or a chat. While a load function runs, the
list sets `aria-busy="true"` and shows a status row at that edge. When the list adds items at the
start, the list keeps the items in view at the same place (a scroll anchor).

## Testing

`@ember-lattice/test-support` has `ListHarness`. It reads only the list DOM and the ARIA
attributes. Read [Installation](/start/installation.md) to set up the harnesses.
This is a part of the guide's test of the example above
(`docs-app/tests/examples/surfaces-list-test.gts`):

```ts
import { ember } from '@harnessed-ts/ember'
import { ListHarness } from '@ember-lattice/test-support'

const list = ListHarness.named(ember(), 'Orders', 'list')
assert.strictEqual(await list.itemCount(), 200)
await assert.harness(list.item('1')).readsAs(/Ada Lovelace/)
```

## Limits

- Typeahead searches only the rendered options.
- The list does not use scaled scroll. Keep the total height below 10M px.
- In a feed, Ctrl+Home and Ctrl+End (move out of the feed) are not done.
