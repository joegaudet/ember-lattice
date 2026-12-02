# Port map

Lattice ports code from two MIT-licensed TanStack projects (see [NOTICE](NOTICE)). Each package
keeps its own map, with one row for each ported file: the Lattice path, the upstream path, the
upstream version, and what changed in the port.

| Package                  | Upstream                                   | Version                                        | Map                                                          |
| ------------------------ | ------------------------------------------ | ---------------------------------------------- | ------------------------------------------------------------ |
| `@ember-lattice/core`    | `TanStack/table` `packages/table-core`     | 9.3.1 (tag `@tanstack/table-core@9.3.1`)       | [packages/core/PORT_MAP.md](packages/core/PORT_MAP.md)       |
| `@ember-lattice/virtual` | `TanStack/virtual` `packages/virtual-core` | 3.19.16 (tag `@tanstack/virtual-core@3.19.16`) | [packages/virtual/PORT_MAP.md](packages/virtual/PORT_MAP.md) |

`pnpm upstream:diff` fetches a newer upstream tag and shows the diff for each mapped file
(spike S12).
