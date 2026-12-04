# ADR 0029: Scroll at the edge during a drag

Status: proposed, 2026-12-04. Plan: `docs/m13-plan.md` section 5.

## Context

A range drag grows the range on `mouseover`. When the pointer leaves the cells, the range
stops, so a user cannot drag past one screen of rows. The fill handle and the row drag have the
same limit.

## Decision

1. A pure function in `@ember-lattice/virtual`, `edgeScrollDelta(pointer, box, insets, zone)`,
   gives the scroll step of one frame on each axis. The step grows with the distance past the
   edge, up to a maximum. The insets are the header and the pinned areas.
2. One helper in the ember layer runs a `requestAnimationFrame` loop while a drag is active. It
   is not a Switchyard machine, because scroll never goes through a machine.
3. The helper scrolls in virtual space through the virtualizer, so scaled scroll (ADR 0003) is
   correct. The inline axis is logical, so RTL is correct (ADR 0004).
4. The range drag uses pointer capture and a hit test by point. Outside the cells, the range
   grows to the edge cell on that axis.
5. The cell range, the fill handle, the row drag and the column move use the helper. A column
   resize does not.

## Consequences

- One behavior for every drag, with one test of the math in Vitest.
- The range drag no longer depends on `mouseover`, so the item-6 hover hook has its own path.
