# ADR 0030: The selection scope

Status: proposed, 2026-12-04. Plan: `docs/m13-plan.md` section 8.

## Context

Row selection is a map of row IDs (the ported TanStack feature). With a server row model, most
rows are not loaded and have no ID in the client. So a user cannot select all the rows that
match a filter, and a Shift range across rows that are not loaded cannot be listed. AG Grid
keeps a server-side selection as "select all" plus a list of toggled rows.

## Decision

1. A new Lattice feature, `rowSelectionScope`, in `latticeFeatures.ts`. The ported
   `rowSelection` feature does not change, so `PORT_MAP.md` and the upstream diff do not change.
2. The scope is `{ kind: 'ids' }` (1.0 behavior) or `{ kind: 'all', except }`. A row that loads
   in an `all` scope is selected unless its ID is in `except`.
3. The protocol gets `SelectionScope` and `parseSelectionScope` with an allow-list, a new limit
   `LIMITS.maxExcept`, JSON Schema and conformance cases. The app sends the scope with its own
   bulk action. The protocol has no new endpoint.
4. Each server gets one helper that turns a scope into a query of keys: Kysely in Node,
   ActiveRecord in Ruby, SQLAlchemy in Python. All three pass the same conformance cases.
5. `data-ag-grid` maps `selectAll` and `toggledNodes` to a scope, and back.
6. The grid sets Shift+click as the row range event by default. A range across rows that are
   not loaded loads them first, up to a limit (open question 11).
7. A change of the filter, the search or the grouping clears an `all` scope and announces it.
   A sort does not (open question 10).
8. `@ember-lattice/state` stores the scope. The schema version goes up, and `migrate.ts` keeps
   1.0 state.

## Consequences

- A bulk action on 100,000 matching rows sends a small scope, not 100,000 IDs.
- The three servers must stay equal. The conformance suite checks this.
