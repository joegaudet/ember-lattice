// Lattice: the features that Lattice adds to the port (ADR 0019). Not ported.
import type { calculatedColumnsFeature } from './calculated-columns/calculatedColumnsFeature.ts'
import type { columnPivotingFeature } from './column-pivoting/columnPivotingFeature.ts'
import type { valueCacheFeature } from './value-cache/valueCacheFeature.ts'

/** The Lattice features that are not in `stockFeatures`. `TableFeatures` accepts their keys. */
export interface LatticeFeatures {
  calculatedColumnsFeature: typeof calculatedColumnsFeature
  columnPivotingFeature: typeof columnPivotingFeature
  valueCacheFeature: typeof valueCacheFeature
}
