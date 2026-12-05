// A ledger for the typed filter stories: a BigInt serial, a quantity with a number column type
// and a status with an enum column type. The test app does not depend on
// `@ember-lattice/column-types`, so the types here are small stand-ins of its shape. This is a
// copy of the data of `tests/ui/typed-filters-test.gts`. A story declares the columns in the
// template form: Serial has the BigInt filter, and Qty and Status give `@type` a column type.

interface Status {
  value: string
  label: string
}
const OPEN: Status = { value: 'open', label: 'Open' }
const HELD: Status = { value: 'held', label: 'On hold' }

export interface Entry {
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
export const numberType = {
  name: 'number',
  filterOps: ['gt', 'lt', 'between', 'in', 'blank'],
  format: (v: unknown) => String(v ?? ''),
  parse: (text: string) => {
    const plain = text.replaceAll(',', '').trim()
    return /^-?\d+(\.\d+)?$/.test(plain) ? Number(plain) : undefined
  },
}

export const enumType = {
  name: 'enum',
  filterOps: ['in', 'notIn', 'blank', 'notBlank'],
  format: (v: unknown) => (v as Status | undefined)?.label ?? '',
  parse: (text: string) => [OPEN, HELD].find(s => s.label === text || s.value === text),
}

/** The rows of the ledger, for `@data`. */
export const ledgerRows = entries()

/** The ID of an entry, for `@getRowId`. */
export const entryId = (e: Entry) => `e${e.id}`

/** A selector for `el` in the filter group of the column with the header `column`. */
export const inFilter = (column: string, el: string) =>
  `[role="group"][aria-label="Filter ${column}"] ${el}`
