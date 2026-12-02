import { LIMITS } from '../limits'
import type { AllowList, Row } from '../types'

/** ASCII strings and integers only, so every language and database gives the same values. */
export const peopleColumns: AllowList = [
  {
    name: 'id',
    type: 'number',
    key: true,
    filter: ['eq', 'ne', 'in', 'notIn', 'lt', 'gt', 'between'],
    sort: true,
  },
  {
    name: 'name',
    type: 'string',
    filter: ['eq', 'ne', 'in', 'contains', 'startsWith', 'endsWith', 'blank', 'notBlank'],
    sort: true,
    search: true,
    aggregate: ['count', 'first', 'last', 'min', 'max'],
  },
  {
    name: 'dept',
    type: 'string',
    filter: ['eq', 'in', 'notIn', 'blank', 'notBlank'],
    sort: true,
    group: true,
    search: true,
    aggregate: ['count'],
  },
  { name: 'region', type: 'string', filter: ['eq', 'in'], sort: true, group: true },
  {
    name: 'salary',
    type: 'number',
    filter: ['eq', 'ne', 'lt', 'lte', 'gt', 'gte', 'in', 'notIn', 'between', 'blank'],
    sort: true,
    aggregate: ['sum', 'avg', 'min', 'max', 'count', 'first', 'last'],
  },
  {
    name: 'hired',
    type: 'date',
    filter: ['lt', 'gt', 'gte', 'between', 'inRange', 'blank'],
    sort: true,
    aggregate: ['min', 'max'],
  },
  { name: 'active', type: 'boolean', filter: ['eq', 'ne', 'blank'], sort: true, group: true },
]

export const peopleRows: Row[] = [
  {
    id: 1,
    name: 'Ann',
    dept: 'eng',
    region: 'west',
    salary: 120,
    hired: '2019-01-15',
    active: true,
  },
  {
    id: 2,
    name: 'bob',
    dept: 'eng',
    region: 'east',
    salary: 95,
    hired: '2020-03-01',
    active: false,
  },
  {
    id: 3,
    name: 'Cid',
    dept: 'eng',
    region: 'west',
    salary: null,
    hired: '2018-07-20',
    active: true,
  },
  { id: 4, name: 'Dee', dept: 'ops', region: 'east', salary: 80, hired: null, active: true },
  {
    id: 5,
    name: null,
    dept: 'ops',
    region: 'east',
    salary: 60,
    hired: '2021-11-30',
    active: false,
  },
  { id: 6, name: '', dept: 'ops', region: 'west', salary: 75, hired: '2017-05-05', active: null },
  {
    id: 7,
    name: 'Eve',
    dept: 'sales',
    region: 'west',
    salary: 110,
    hired: '2020-03-01',
    active: true,
  },
  {
    id: 8,
    name: 'fay',
    dept: 'sales',
    region: null,
    salary: 50,
    hired: '2022-02-14',
    active: false,
  },
  { id: 9, name: 'Gus', dept: null, region: 'east', salary: 65, hired: '2016-09-09', active: true },
  {
    id: 10,
    name: 'hal',
    dept: 'sales',
    region: 'east',
    salary: null,
    hired: '2019-12-31',
    active: null,
  },
  {
    id: 11,
    name: 'Ivy',
    dept: 'eng',
    region: null,
    salary: 130,
    hired: '2023-06-01',
    active: true,
  },
  {
    id: 12,
    name: 'Jon',
    dept: 'ops',
    region: 'west',
    salary: 85,
    hired: '2018-01-01',
    active: false,
  },
]

/** One more distinct `bucket` value than `LIMITS.maxPivotValues`, for the pivot width case. */
export const wideColumns: AllowList = [
  { name: 'id', type: 'number', key: true, sort: true, aggregate: ['count'] },
  { name: 'bucket', type: 'number', group: true },
]

export const wideRows: Row[] = Array.from({ length: LIMITS.maxPivotValues + 1 }, (_, i) => ({
  id: i + 1,
  bucket: i + 1,
}))
