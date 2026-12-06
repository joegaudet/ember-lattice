---
'@ember-lattice/virtual': minor
---

The `Virtualizer` marks a scroll of the user (ADR 0030). `isUserScrolling` is true from a scroll
event that the virtualizer did not cause until the scroll ends. The new option
`onUserScrollChange` gets a call when it changes, and does not call `onChange`.
`hasScrollCommand` is true while a `scrollToIndex` or a `scrollToOffset` has not landed.
