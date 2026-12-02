// The row number column: the display position of each row, pinned at the inline start.
import { latticeLocale } from '@ember-lattice/core'
import type { LatticeLocale } from '@ember-lattice/core'
import type { LatticeColumnMeta } from './types.ts'

/** The column def of the row number column. */
export interface RowNumberColumnDef {
  id: string
  header: string
  size: number
  enableSorting: false
  enableResizing: false
  meta: { lattice: LatticeColumnMeta }
}

/**
 * A column def for row numbers. Put it in the `columns` of the table. The grid pins it at the
 * inline start and shows the 1-based display position of each row (ADR 0018).
 * The default header is the locale text of `locale` (`latticeLocale(owner)`), or English.
 */
export function rowNumberColumn(
  options: { header?: string; size?: number; locale?: LatticeLocale } = {},
): RowNumberColumnDef {
  return {
    id: '__lattice_row_number',
    header:
      options.header ?? (options.locale ?? latticeLocale(undefined)).t('grid.rowNumberHeader'),
    size: options.size ?? 56,
    enableSorting: false,
    enableResizing: false,
    meta: { lattice: { rowNumber: true, cellKind: 'cheap', align: 'end' } },
  }
}
