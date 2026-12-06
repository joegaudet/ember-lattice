---
'@ember-lattice/ember': minor
---

`LatticeList` gets the calls that a diff view needs (ADR 0030):

- `@estimateSize` takes a function `(item, index) => px`, or a number as before.
- The block gets the same item while the item, its index and its place do not change. So a
  scroll does not render the items again that stay in range.
- `LatticeList.handle()` makes a `ListHandle`. Give it to `@handle`. Then
  `handle.scrollToItem(id, { align, behavior })` scrolls an item into the view.
- `@onUserScroll` gets `{ scrolling, firstId, firstIndex }` when a scroll of the user starts and
  ends. `handle.isUserScrolling` is true during the scroll. A scroll of the user stops a handle
  scroll that has not landed.
