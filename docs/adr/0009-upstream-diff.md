# ADR 0009: The upstream diff (spike S12)

Status: accepted, 2026-12-01.

## Context

Lattice ports `@tanstack/table-core` 9.3.1 and `@tanstack/virtual-core` 3.19.16. Lattice does
not depend on these packages, so upstream fixes do not come by themselves. The maintainer must
see what changed upstream in each ported file, and port only the fixes that Lattice needs.

## Decision

`pnpm upstream:diff` runs `scripts/upstream-diff.mjs`.

1. It reads the pin of each package from the root `PORT_MAP.md` (the first word of the
   Version cell).
2. It reads the map of each package: `packages/core/PORT_MAP.md` and
   `packages/virtual/PORT_MAP.md`. Each row is one ported file:
   `Lattice path | Upstream path | Version | Changes in the port`.
3. It finds the newest stable tag `@tanstack/table-core@X` and `@tanstack/virtual-core@X` with
   `git ls-remote`. It does not use prerelease tags. `--project table --to 9.4.0` gives the
   target for one upstream. The two upstreams have different version lines, so `--to` needs
   `--project`.
4. It fetches the pinned tags and the target tag into `.upstream/table` and
   `.upstream/virtual`. The fetch is shallow (`--depth=1`) and has no blobs
   (`--filter=blob:none`). Git gets a blob only when a diff needs it.
5. For each row, it prints `git diff <row version> <target> -- <upstream path>`, or
   "unchanged".
6. It lists the files that upstream added in the package folder between the pin and the
   target, and that the map does not have.

The script never changes HEAD or the work tree of `.upstream/*`. The port reads the pinned
source there.

### The Upstream path format

Write the path from the root of the upstream repo, for example
`packages/table-core/src/core/table/constructTable.ts`. A path without the package folder
(`src/core/table/constructTable.ts`) also works: the script adds the folder. The Version cell
is the upstream version of the file at the time of the port, as a plain version (`9.3.1`).

## Consequences

- The tests use no network. They make a git repo with tags in a temp folder and fetch from it
  with a `file://` URL.
- After a fix is ported, the maintainer changes the Version cell of the row. The next diff
  then starts from the new version.
- The script shows diffs only. A person decides what to port.
