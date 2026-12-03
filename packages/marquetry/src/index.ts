import { defineRegistry } from '@ember-marquetry/ember'
import { latticeCatalog } from './catalog.ts'
import LatticeBoard from './lattice-board.gts'
import LatticeGrid from './lattice-grid.gts'
import LatticeList from './lattice-list.gts'

export { latticeCatalog, latticeDefinitions, type LatticeDefinitions } from './catalog.ts'
export { moveCard } from './lattice-board.gts'

/** A Glimmer component for each component of `latticeCatalog`: `mergeRegistries(registry, latticeRegistry)`. */
export const latticeRegistry = defineRegistry(latticeCatalog, {
  LatticeGrid,
  LatticeList,
  LatticeBoard,
})
