# Board

`LatticeBoard` shows items in lanes, for example orders by status. Each lane is a virtual
`LatticeList` with the `listbox` role. Use it for kanban boards.

## Orders by status

The lane titles of the board are `h3` headings. Put the board under an `h2`, so the heading
levels go up by one.

<Example @name="surfaces-board" @title="Orders by status" @fullWidth={{true}} />

Drag a card to a different lane. Or focus a card, press Space to pick it up, press an arrow key
to move it, and press Space to drop it.

## A move is an edit

The board does not change `@items`. It calls `@onMove(item, toLane, toIndex, fromLane)`, and
the app changes the data.

- If `@onMove` returns a promise, the card shows its new place until the promise settles.
- If the promise rejects, the card goes back to its old place. The board announces "Could not
  move" and the card name.
- A drop at the old place does not call `@onMove`.

With a data source from `@ember-lattice/data`, a move is a `mutate` call with an `update` op.

## Arguments

| Argument        | Meaning                                                        |
| --------------- | -------------------------------------------------------------- |
| `@items`        | All the items of the board.                                    |
| `@label`        | Required. The accessible name of the board.                    |
| `@getItemId`    | Required. The ID of an item.                                   |
| `@lanes`        | The lane keys, in order.                                       |
| `@laneOf`       | The lane key of an item.                                       |
| `@laneLabel`    | The label of a lane.                                           |
| `@onMove`       | `(item, toLane, toIndex, fromLane)`. Called when a card drops. |
| `@estimateSize` | The card height in px before the lane measures a card.         |
| `@cardLabel`    | `item => string`. The card name in the announcements.          |

## Keyboard

| Key                   | Action                                                     |
| --------------------- | ---------------------------------------------------------- |
| Space                 | Pick up the focused card, or drop the card.                |
| ArrowUp, ArrowDown    | Move the card in its lane.                                 |
| ArrowRight, ArrowLeft | Move the card to the next or the previous lane. RTL swaps. |
| Enter                 | Drop the card.                                             |
| Escape                | Cancel the move.                                           |

The board announces each step in a live region.

## Styles

`lattice.css` styles the board: the lanes, the titles, the drop line and the drag preview. Two
tokens set the size of a lane:

| Token                         | Default |
| ----------------------------- | ------- |
| `--lt-board-lane-inline-size` | `18rem` |
| `--lt-board-list-block-size`  | `24rem` |

Each lane has a fixed list height, so a lane virtualizes also in a parent with no height. Your
app styles the content of each card.
