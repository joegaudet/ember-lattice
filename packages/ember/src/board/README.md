# Board

`LatticeBoard` shows items in lanes, for example issues by status. Each lane is a virtual
`LatticeList` with `@role="listbox"`. The contract is `docs/prd/2026-12-01-m3-list-board-contract/index.html`,
section 2.

```hbs
<LatticeBoard
  @items={{this.issues}}
  @label='Issues by status'
  @getItemId={{this.idOf}}
  @lanes={{this.statuses}}
  @laneOf={{this.statusOf}}
  @laneLabel={{this.statusLabel}}
  @onMove={{this.move}}
  @estimateSize={{88}}
  as |issue|
>
  <IssueCard @issue={{issue}} />
</LatticeBoard>
```

## Arguments

| Argument        | Meaning                                                                                                |
| --------------- | ------------------------------------------------------------------------------------------------------ |
| `@items`        | All the items of the board.                                                                            |
| `@label`        | Required. The accessible name of the board.                                                            |
| `@getItemId`    | Required. The ID of an item.                                                                           |
| `@lanes`        | The lane keys, in order. An item with a lane key that is not here is not shown.                        |
| `@laneOf`       | The lane key of an item.                                                                               |
| `@laneLabel`    | The label of a lane. The lane title and the lane listbox use it.                                       |
| `@onMove`       | `(item, toLane, toIndex, fromLane)`. The board calls it when a card drops.                             |
| `@estimateSize` | The card height in px before the lane measures a card.                                                 |
| `@cardLabel`    | `item => string`. The card name in the announcements. The default is the card text.                    |
| `@headingLevel` | The heading level of the lane titles. Use one more than the heading above the board. The default is 3. |

## A move is an edit

The board does not change `@items`. It calls `@onMove`, and the app changes the data.

- `toIndex` is the index of the card in `toLane` after the move. For a move down in the same
  lane, the card first leaves its old place.
- If `@onMove` returns a promise, the card shows its new place until the promise settles.
- If the promise rejects, the card goes back to its old place, and the board announces
  "Could not move <card>. It is back in <lane>."
- If `@onMove` returns no promise, the board shows the data at once. Change the data before
  `@onMove` returns.
- A drop at the old place does not call `@onMove`.
- If `@onMove` throws, the board puts the card back and announces the failure, as for a
  reject. Then it throws the error again.

## Pointer

- Press on a card and move 4 px or more to start a drag. The board then shows
  `.lt-board-drag-preview` under the pointer.
- `.lt-board-drop-line` shows the drop place between two cards.
- Release the pointer to drop. Press Escape to cancel.
- Touch: `.lt-board-card` has an inline `touch-action: none`, so a touch pan on a card starts a
  drag. Outside the cards, a touch pan scrolls the page and the lanes.
- A lane scrolls when the pointer is near its top or bottom edge.
- The click after a drag does not select the card.

## Keyboard

The board follows the APG advice for drag and drop.

1. Focus a card, then press Space to pick it up.
2. Press ArrowUp or ArrowDown to move the card in its lane.
3. Press ArrowRight or ArrowLeft to move the card to the next or the previous lane. In RTL, the
   two keys swap. The card goes to the place at its height in the view of the new lane.
4. Press Space (or Enter) to drop the card. Press Escape to cancel.

The move also cancels, and the card goes back to its old place, when:

- The focus goes to an element out of the board (for example, Tab).
- The user presses the pointer out of the board.
- The card is not in the data after a change of `@items`. The board then announces
  "Move canceled. <card> is not on the board."

After these cancels, the board does not move the focus.

The board announces each step in `.lt-board-live` (`aria-live="assertive"`). The card that is
picked up has the `data-picked-up` attribute.

## DOM for the theme

| Class                    | Meaning                                                             |
| ------------------------ | ------------------------------------------------------------------- |
| `.lt-board`              | The board. Give it `position: relative`: the preview is in it.      |
| `.lt-board-lane`         | A lane. Give it a fixed `inline-size` and `position: relative`.     |
| `.lt-board-lane-title`   | The lane title. `.lt-board-lane-count` holds the number of cards.   |
| `.lt-board-card`         | A wrapper around the card block, in the listbox option.             |
| `.lt-board-drop-line`    | The drop line. The board sets `inset-block-start` in the lane.      |
| `.lt-board-drag-preview` | The card under the pointer. The board sets its place and its width. |
| `.lt-board-live`         | The live region. It is visually hidden with inline styles.          |

## Limits

- The pointer drop place must be in the rendered part of a lane. Auto-scroll brings more cards
  into range.
- A touch pan that starts on a card does not scroll the lane or the page.
- A focus that goes out of the browser window does not cancel a keyboard move.
