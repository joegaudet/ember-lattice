// `forGrid` keeps the row type of the source. The grid then gets its row type from `@rowModel`,
// as it does from `@data`, and a `@value` function can take the row type (ADR 0028).
import { describe, expect, expectTypeOf, it } from 'vitest'
import type { TableFeatures } from '@ember-lattice/core'
import { arrayDataSource } from '../src/array-source.ts'
import { CursorRowModel } from '../src/cursor.ts'
import { InfiniteRowModel } from '../src/infinite.ts'
import { ServerRowModel } from '../src/server.ts'
import type { DataSource } from '../src/types.ts'
import { ViewportRowModel } from '../src/viewport.ts'

interface Person {
  id: number
  name: string
}

function made(source: DataSource<Person>) {
  return {
    server: ServerRowModel.forGrid({ source }),
    infinite: InfiniteRowModel.forGrid({ source }),
    cursor: CursorRowModel.forGrid({ source }),
    viewport: ViewportRowModel.forGrid({ source }),
  }
}
type Made = ReturnType<typeof made>

describe('forGrid', () => {
  it('gives a function for each row model', () => {
    const source = arrayDataSource<Person>([], [{ name: 'id', type: 'number', key: true }])
    for (const make of Object.values(made(source))) expect(make).toBeTypeOf('function')
  })

  it('makes a function that gives a row model of the row type of the source', () => {
    expectTypeOf<ReturnType<Made['server']>>().toEqualTypeOf<
      ServerRowModel<TableFeatures, Person>
    >()
    expectTypeOf<ReturnType<Made['infinite']>>().toEqualTypeOf<
      InfiniteRowModel<TableFeatures, Person>
    >()
    expectTypeOf<ReturnType<Made['cursor']>>().toEqualTypeOf<
      CursorRowModel<TableFeatures, Person>
    >()
    expectTypeOf<ReturnType<Made['viewport']>>().toEqualTypeOf<
      ViewportRowModel<TableFeatures, Person>
    >()
  })

  it('takes a table that the grid gives', () => {
    expectTypeOf<Made['server']>().parameter(0).toEqualTypeOf<object>()
  })
})
