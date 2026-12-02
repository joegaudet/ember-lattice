# Lattice

The plan and every decision behind it: [docs/plan.md](docs/plan.md). Change a decision only
with the maintainer's agreement, and record the change at the top of the plan. Each spike and
each design choice gets an ADR in `docs/adr/`.

## The gate

Run the gate; do not assume it. Use Node 24: prefix each command with
`volta run --node 24.11.1`.

- `pnpm build`
- `pnpm typecheck`
- `pnpm lint`
- `pnpm format:check`
- `pnpm test` (Vitest: the plain TypeScript packages and the scripts)
- `pnpm test:ember` (the Ember packages and the spikes, in `test-app`)

## Rules

- Write the test first, and see it fail.
- The port: port the TanStack test file first, see it fail, then port the source. Add each
  ported file to `PORT_MAP.md` with its upstream path and version.
- Lattice has no dependency on any `@tanstack/*` package. The upstream source for the port is
  in `.upstream/` (not in git; `pnpm upstream:diff` fetches it).
- Core and virtual import nothing from Joinery, Formwright or Switchyard.
- `protocol` imports nothing from Ember.
- Scroll, virtualization and cell render never go through a Switchyard machine.
- Every render test ends in an axe audit.
- Guide tests (`docs-app/tests/examples/`) use the harnesses of `@ember-lattice/test-support`
  (`GridHarness`, `ListHarness`, `BoardHarness` and the others), not CSS selectors. When a test
  needs an action or a read that a harness does not have, add it to the harness, with a harness
  test in `test-app/tests/test-support/`.
- Type checks use `@sindresorhus/is`, not `typeof`, where a check is needed at runtime.
- Write all prose in ASD-STE100 Simplified Technical English.
