---
'@ember-lattice/ember': minor
---

`LatticeBoard` has a template form (ADR 0028, FR-10). With no `@lanes`, the block declares the
lanes and the card: one `<b.Lane @key @label>` for each lane, in template order, and
`<b.Card as |item|>` for the content of each card. An optional `<:header as |lane|>` block in a
lane replaces the label and the count in the lane title. `@label` of a lane is the lane name:
the title, the name of the lane listbox and the text of the announcements. A lane in an
`{{#if}}` block takes its place in the template.

The engine form does not change: with `@lanes` and `@laneLabel`, the block is the content of
each card. `@getItemId` is now optional. The default is the `id` key of the item, as text.

The package also exports `DeclarationRegistry`, the registry of the declarations of the
template form, for the other Lattice packages.
