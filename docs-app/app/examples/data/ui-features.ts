// The features of the grid UI examples. The grid has sorting, pinning, visibility, order and
// selection by default. The UI also writes filters, facets, the quick filter and grouping.
import {
  columnFacetingFeature,
  columnFilteringFeature,
  columnGroupingFeature,
  createFacetedRowModel,
  createFacetedUniqueValues,
  createFilteredRowModel,
  globalFilteringFeature,
} from '@ember-lattice/core'
import { globalFilterFn, latticeFilterFns } from '@ember-lattice/ui'

export const uiFeatures = {
  columnFacetingFeature,
  columnFilteringFeature,
  columnGroupingFeature,
  globalFilteringFeature,
  filteredRowModel: createFilteredRowModel(),
  facetedRowModel: createFacetedRowModel(),
  facetedUniqueValues: createFacetedUniqueValues(),
  // Every filter UI writes a protocol filter node. The `node` filter function applies them all.
  filterFns: latticeFilterFns,
}

/** The quick filter searches the text of every column with this function. */
export const uiOptions = { globalFilterFn }
