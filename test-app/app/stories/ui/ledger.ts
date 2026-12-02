// A ledger for the typed filter stories: a BigInt serial, a quantity with a number column type
// and a status with an enum column type. The test app does not depend on
// `@ember-lattice/column-types`, so the types here are small stand-ins of its shape. This is a
// copy of the table of `tests/ui/typed-filters-test.gts`.
import { constructTable } from '@ember-lattice/core'
import type { ColumnDef } from '@ember-lattice/core'
import { features } from 'test-app/ui/fixtures'

interface Status {
  value: string
  label: string
}
const OPEN: Status = { value: 'open', label: 'Open' }
const HELD: Status = { value: 'held', label: 'On hold' }

interface Entry {
  id: number
  serial: bigint
  qty: number
  status: Status
}

/** 2^63: past the safe integers of a Number. */
export const BIG = 2n ** 63n

const entries = (): Entry[] =>
  Array.from({ length: 6 }, (_, i) => ({
    id: i,
    serial: BIG + BigInt(i),
    qty: i * 1000,
    status: i % 2 ? HELD : OPEN,
  }))

/** The shape of the `@ember-lattice/column-types` number type: `1,500` reads as 1500. */
const numberType = {
  name: 'number',
  filterOps: ['gt', 'lt', 'between', 'in', 'blank'],
  format: (v: unknown) => String(v ?? ''),
  parse: (text: string) => {
    const plain = text.replaceAll(',', '').trim()
    return /^-?\d+(\.\d+)?$/.test(plain) ? Number(plain) : undefined
  },
}

const enumType = {
  name: 'enum',
  filterOps: ['in', 'notIn', 'blank', 'notBlank'],
  format: (v: unknown) => (v as Status | undefined)?.label ?? '',
  parse: (text: string) => [OPEN, HELD].find(s => s.label === text || s.value === text),
}

export function makeLedger() {
  const columns: Array<ColumnDef<typeof features, Entry>> = [
    {
      id: 'serial',
      header: 'Serial',
      accessorKey: 'serial',
      filterFn: 'node',
      meta: { latticeUi: { filter: 'bigint' } },
    },
    {
      id: 'qty',
      header: 'Qty',
      accessorKey: 'qty',
      filterFn: 'node',
      meta: { columnType: numberType },
    },
    {
      id: 'status',
      header: 'Status',
      accessorKey: 'status',
      filterFn: 'node',
      meta: { columnType: enumType },
    },
  ]
  return constructTable({
    features,
    columns,
    data: entries(),
    getRowId: (e: Entry) => `e${e.id}`,
  })
}

/** A selector for `el` in the filter group of the column with the header `column`. */
export const inFilter = (column: string, el: string) =>
  `[role="group"][aria-label="Filter ${column}"] ${el}`
