# ADR 0031: Range extend with a row model

Status: proposed, 2026-12-04. Plan: `docs/m13-plan.md` section 6.

## Context

With `@rowModel`, a press ends the grid range, and Shift+click does not extend it. The range of
the engine needs row objects, and a row that is not loaded has none.

## Decision

1. With `@rowModel`, the grid range is a range of display indexes, with an anchor index.
2. Shift+click and Shift+arrows extend the range from the anchor, also across rows that are not
   loaded.
3. A copy of rows that are not loaded is refused (ADR 0028). A fill or a paste over them is
   refused, as a paste is in 1.0.

## Consequences

- The same keys and pointer actions work with and without a row model.
- Range sums in the status bar count loaded rows only, and say so.
