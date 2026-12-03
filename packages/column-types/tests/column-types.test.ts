import { describe, expect, it } from 'vitest'
import { Decimal, Money, Percent } from '@millwork-ts/core'
import { Enum } from '@real-enums/core'
import {
  bigintType,
  booleanType,
  columnType,
  dateType,
  datetimeType,
  decimalType,
  emailType,
  enumType,
  jsonType,
  matchesFilter,
  moneyType,
  numberType,
  percentType,
  textType,
  urlType,
} from '../src/index.ts'
import {
  constructTable,
  columnFilteringFeature,
  createFilteredRowModel,
  createSortedRowModel,
  rowAggregationFeature,
  rowSortingFeature,
} from '../../core/src/index.ts'
import { testFeatures } from '../../core/tests/fixtures/features.ts'

class Status extends Enum {
  static Open = Status.of('open')
  static Held = Status.of('on_hold')
  static Closed = Status.of('closed')
}

const usd = (text: string) => Money.fromDecimal(text, 'USD')

describe('format and parse are locale-aware', () => {
  it('number', () => {
    expect(numberType.format(1234.5, 'en-US')).toBe('1,234.5')
    expect(numberType.format(1234.5, 'de-DE')).toBe('1.234,5')
    expect(numberType.parse('1.234,5', 'de-DE')).toBe(1234.5)
    expect(numberType.parse('1,234.5', 'en-US')).toBe(1234.5)
    expect(numberType.parse('abc')).toBeUndefined()
  })

  it('money keeps every digit and the currency', () => {
    const money = moneyType({ currency: 'USD' })
    const big = usd('12345678901234567.25')
    expect(money.format(big, 'en-US')).toBe('$12,345,678,901,234,567.25')
    expect(money.format(usd('-0.50'), 'en-US')).toBe('-$0.50')
    expect(money.parse('$1,234.50', 'en-US')?.equals(usd('1234.50'))).toBe(true)
    expect(money.parse('12,5 EUR', 'de-DE')?.equals(Money.fromDecimal('12.5', 'EUR'))).toBe(true)
    expect(money.parse('x')).toBeUndefined()
  })

  it('decimal and percent', () => {
    expect(decimalType.format(Decimal.from('1234.500'), 'en-US')).toBe('1,234.500')
    expect(decimalType.parse('1.234,5', 'de-DE')?.equals(Decimal.from('1234.5'))).toBe(true)
    const p = percentType.parse('7.5%')!
    expect(p.equals(Percent.fromFraction(Decimal.from('0.075')))).toBe(true)
    expect(percentType.format(p, 'en-US')).toBe('7.5%')
  })

  it('date and datetime', () => {
    const d = dateType.parse('2024-03-01')!
    expect(dateType.format(d, 'en-US')).toBe('Mar 1, 2024')
    expect(dateType.format(d, 'de-DE')).toBe('01.03.2024')
    expect(dateType.parse('nope')).toBeUndefined()
    const dt = datetimeType.parse('2024-03-01T13:05:00Z')!
    expect(dt.getTime()).toBe(Date.UTC(2024, 2, 1, 13, 5))
  })

  it('boolean, enum, url, email, json, text', () => {
    expect(booleanType.parse('yes')).toBe(true)
    expect(booleanType.parse('0')).toBe(false)
    expect(booleanType.format(true)).toBe('Yes')
    const status = enumType(Status)
    expect(status.format(Status.Held)).toBe('On_hold')
    expect(status.parse('on_hold')).toBe(Status.Held)
    expect(status.parse('Closed')).toBe(Status.Closed)
    expect(urlType.parse('javascript:alert(1)')).toBeUndefined()
    expect(urlType.parse('https://example.com/a')?.href).toBe('https://example.com/a')
    expect(emailType.parse('Ann@EXAMPLE.com')).toBe('Ann@example.com')
    expect(emailType.parse('not an email')).toBeUndefined()
    expect(jsonType.parse('{"a":1}')).toEqual({ a: 1 })
    expect(jsonType.parse('{')).toBeUndefined()
    expect(jsonType.format({ a: 1 })).toBe('{"a":1}')
    expect(textType.format(null)).toBe('')
  })
})

describe('compare, filter and aggregate', () => {
  it('compares each type in its own order', () => {
    const status = enumType(Status)
    expect(status.compare(Status.Closed, Status.Open)).toBeGreaterThan(0)
    expect(moneyType().compare(usd('2.5'), usd('10'))).toBeLessThan(0)
    expect(textType.compare('item2', 'item10')).toBeLessThan(0)
    expect(booleanType.compare(false, true)).toBeLessThan(0)
  })

  it('gives each type a default filter op set', () => {
    expect(textType.filterOps).toContain('contains')
    expect(numberType.filterOps).toContain('between')
    expect(enumType(Status).filterOps).toEqual(['in', 'notIn', 'blank', 'notBlank'])
    expect(numberType.aggregate).toBe('sum')
    expect(textType.aggregate).toBe('count')
  })

  it('matches contains against the locale text and a locale-independent form', () => {
    const contains = (type: Parameters<typeof matchesFilter>[0], value: unknown, text: string) =>
      matchesFilter(type, value, { op: 'contains', value: text })
    expect(contains(numberType, 1234.5, '1234')).toBe(true)
    expect(contains(numberType, 1234.5, '1,234')).toBe(true)
    expect(contains(numberType, 1234.5, '999')).toBe(false)
    expect(contains(moneyType(), usd('1234.50'), '1234.5')).toBe(true)
    expect(contains(decimalType, Decimal.from('98765.4321'), '765.43')).toBe(true)
    expect(contains(dateType, '2024-03-01', '2024-03')).toBe(true)
    expect(contains(textType, 'Hello', 'ell')).toBe(true)
  })

  it('sums money exactly and refuses mixed currencies', () => {
    const money = moneyType()
    expect(money.sum!([usd('0.10'), usd('0.20'), undefined])!.equals(usd('0.30'))).toBe(true)
    expect(money.sum!([usd('1'), Money.fromDecimal('1', 'EUR')])).toBeUndefined()
    expect(decimalType.sum!([Decimal.from('0.1'), Decimal.from('0.25')])!.toString()).toBe('0.35')
  })
})

describe('columnType on an engine column', () => {
  const data = [
    { id: 1, status: Status.Closed, total: usd('20') },
    { id: 2, status: Status.Open, total: usd('5.25') },
    { id: 3, status: null, total: usd('100') },
    { id: 4, status: Status.Held, total: null },
  ]
  const features = testFeatures({
    columnFilteringFeature,
    rowSortingFeature,
    rowAggregationFeature,
    filteredRowModel: createFilteredRowModel(),
    sortedRowModel: createSortedRowModel(),
  })
  const table = () =>
    constructTable({
      features,
      data,
      columns: [
        columnType(enumType(Status), { accessorKey: 'status' }),
        columnType(moneyType({ currency: 'USD' }), { accessorKey: 'total' }),
      ],
    })
  const ids = (rows: { original: { id: number } }[]) => rows.map(r => r.original.id)

  it('sorts by the type order, nulls last', () => {
    const t = table()
    t.setSorting([{ id: 'status', desc: false }])
    expect(ids(t.getSortedRowModel().rows)).toEqual([2, 4, 1, 3])
    // A null sorts as the largest value, so a descending sort puts it first.
    t.setSorting([{ id: 'total', desc: true }])
    expect(ids(t.getSortedRowModel().rows)).toEqual([4, 3, 1, 2])
  })

  it('ignores a filter value that is not a typed filter', () => {
    const t = table()
    t.setColumnFilters([{ id: 'status', value: 'open' }])
    expect(ids(t.getFilteredRowModel().rows)).toEqual([1, 2, 3, 4])
    t.setColumnFilters([{ id: 'status', value: { op: 'nope', value: 1 } }])
    expect(ids(t.getFilteredRowModel().rows)).toEqual([1, 2, 3, 4])
  })

  it('filters with an op and a value, and parses a text value', () => {
    const t = table()
    t.setColumnFilters([{ id: 'status', value: { op: 'in', value: [Status.Open, Status.Held] } }])
    expect(ids(t.getFilteredRowModel().rows)).toEqual([2, 4])
    t.setColumnFilters([{ id: 'total', value: { op: 'gt', value: '$10.00' } }])
    expect(ids(t.getFilteredRowModel().rows)).toEqual([1, 3])
  })

  it('counts the values that are not blank for a type with no sum, with no registry', () => {
    expect(table().getColumn('status')!.getAggregationValue()).toBe(3)
  })

  it('aggregates with the type sum and keeps the type in meta', () => {
    const t = table()
    const total = t.getColumn('total')!
    expect((total.getAggregationValue() as Money).equals(usd('125.25'))).toBe(true)
    expect((total.columnDef.meta as { columnType: { name: string } }).columnType.name).toBe('money')
  })
})

describe('bigint', () => {
  const big = 2n ** 64n

  it('reads integer text exactly in a locale, and refuses other text with no throw', () => {
    expect(bigintType.parse('18,446,744,073,709,551,616', 'en-US')).toBe(big)
    expect(bigintType.parse('18.446.744.073.709.551.616', 'de-DE')).toBe(big)
    expect(bigintType.parse('-0042')).toBe(-42n)
    expect(bigintType.parse('1.5', 'en-US')).toBeUndefined()
    expect(bigintType.parse('1e3')).toBeUndefined()
    expect(bigintType.parse('abc')).toBeUndefined()
    expect(bigintType.parse('')).toBeUndefined()
    expect(bigintType.format(big, 'en-US')).toBe('18,446,744,073,709,551,616')
    expect(bigintType.plain!(big)).toBe('18446744073709551616')
  })

  it('compares, filters and sums exactly past the safe integers', () => {
    expect(bigintType.compare(big + 1n, big)).toBeGreaterThan(0)
    expect(matchesFilter(bigintType, big + 1n, { op: 'gt', value: '18446744073709551616' })).toBe(
      true,
    )
    expect(matchesFilter(bigintType, big, { op: 'between', value: [big, `${big + 2n}`] })).toBe(
      true,
    )
    expect(matchesFilter(bigintType, big, { op: 'eq', value: 'x' })).toBe(false)
    expect(bigintType.sum!([big, null, big])).toBe(big * 2n)
    expect(bigintType.filterOps).toContain('between')
  })
})

describe('the values of a closed type', () => {
  it('an enum type lists its values in declaration order', () => {
    expect(enumType(Status).values!()).toEqual(Status.values)
    expect(numberType.values).toBeUndefined()
  })
})

describe('the leaves that the UI filters write', () => {
  // The filters panel writes protocol leaves `{ column, op, value }`: the typed filter reads them.
  const row = (value: unknown) => ({ getValue: () => value })

  it('a number leaf, a BigInt text leaf and an enum label list', () => {
    const qty = columnType(numberType, { accessorKey: 'qty' }).filterFn
    expect(qty(row(3000), 'qty', { column: 'qty', op: 'gt', value: 2500 })).toBe(true)
    expect(qty(row(2000), 'qty', { column: 'qty', op: 'gt', value: 2500 })).toBe(false)
    const serial = columnType(bigintType, { accessorKey: 'serial' }).filterFn
    const big = { column: 'serial', op: 'gt', value: '9223372036854775811' }
    expect(serial(row(2n ** 63n + 4n), 'serial', big)).toBe(true)
    expect(serial(row(2n ** 63n + 3n), 'serial', big)).toBe(false)
    const status = columnType(enumType(Status), { accessorKey: 'status' }).filterFn
    const labels = { column: 'status', op: 'in', value: [Status.Open.label] }
    expect(status(row(Status.Open), 'status', labels)).toBe(true)
    expect(status(row(Status.Held), 'status', labels)).toBe(false)
  })
})

describe('a typed filter with a tree of leaves', () => {
  const row = (value: unknown) => ({ getValue: () => value })
  const def = columnType(enumType(Status), { accessorKey: 'status' })

  it('reads the `or` node of a set filter with "(Blanks)", and `and` and `not` nodes', () => {
    const openOrBlank = {
      op: 'or',
      nodes: [
        { column: 'status', op: 'in', value: ['Open'] },
        { column: 'status', op: 'blank' },
      ],
    }
    expect(def.filterFn(row(Status.Open), 'status', openOrBlank)).toBe(true)
    expect(def.filterFn(row(null), 'status', openOrBlank)).toBe(true)
    expect(def.filterFn(row(Status.Held), 'status', openOrBlank)).toBe(false)
    const notOpen = { op: 'not', node: { column: 'status', op: 'in', value: ['Open'] } }
    expect(def.filterFn(row(Status.Open), 'status', notOpen)).toBe(false)
    expect(def.filterFn(row(Status.Held), 'status', notOpen)).toBe(true)
    const both = { op: 'and', nodes: [notOpen, { column: 'status', op: 'notBlank' }] }
    expect(def.filterFn(row(null), 'status', both)).toBe(false)
    expect(def.filterFn(row(Status.Closed), 'status', both)).toBe(true)
  })

  it('keeps a tree as a filter: autoRemove removes only an empty leaf', () => {
    const tree = { op: 'or', nodes: [{ column: 'status', op: 'blank' }] }
    expect(def.filterFn.autoRemove(tree)).toBe(false)
    expect(def.filterFn.autoRemove({ op: 'eq', value: '' })).toBe(true)
  })
})
