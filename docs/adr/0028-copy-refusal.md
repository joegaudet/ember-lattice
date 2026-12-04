# ADR 0028: A copy that cannot be wrong

Status: proposed, 2026-12-04. Plan: `docs/m13-plan.md` section 4.

## Context

In 1.0, a copy with `@rowModel` writes an empty line for each row that is not loaded. The user
does not see an error, and the pasted data is wrong. A copy also has no size limit: a range of
all rows makes one array of all its cells. Many ranges join one after the other, which no
spreadsheet does. A paste with rows that are not loaded is already refused as a whole.

## Decision

1. One function, `planCopy(ranges)`, makes the copy for Ctrl+C and for the menu Copy. It gives
   `{ blocks }` or `{ refused: CopyRefusal }`.
2. `CopyRefusal` is `notLoaded`, `failed`, `tooLarge` or `manyRanges`. The order of the checks is
   `manyRanges`, `tooLarge`, `failed`, `notLoaded`, so the cheapest check runs first.
3. A refusal writes nothing to the clipboard. The grid announces the reason in the
   `grid.messages` live region (ADR 0026) with locale text (ADR 0024), and calls
   `@onCopyRefused(reason)`.
4. With `notLoaded`, the grid asks the row model to load the rows of the range. It does not wait
   in the copy event, because a clipboard event is synchronous.
5. `@copyLimit` sets the limit in cells. Open question 12 asks for the default.
6. The menu `copyText` returns `{ text } | { refused }`. This changes a public type, so the
   release is minor.

## Consequences

- A copy is either complete or refused, with a reason that a screen reader announces.
- `manyRanges` changes 1.0 behavior. Open question 9 asks if it is the default or opt-in.
