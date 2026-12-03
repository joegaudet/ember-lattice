import { LIMITS } from '../limits'
import type { AllowList, ColumnSchema, Row } from '../types'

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

/**
 * Tree data (ADR 0022): one tree in two forms. `tree_parent` has a self-referencing parent column.
 * `tree_path` has a materialized path: the ancestor keys joined with `/`, and `''` for a root.
 */
const treeNodes: [id: number, parent: number | null, name: string, size: number | null][] = [
  [1, null, 'docs', 10],
  [2, null, 'src', 20],
  [3, null, 'empty', 5],
  [4, 2, 'api', 7],
  [5, 2, 'ui', 3],
  [6, 1, 'readme', 1],
  [7, 1, 'guide', 4],
  [8, 4, 'v1', 2],
  [9, 4, 'v2', 6],
  [10, 7, 'Notes', null],
  [11, 4, 'old', null],
]

const treeColumn = (tree: ColumnSchema): AllowList => [
  { name: 'id', type: 'number', key: true, filter: ['eq', 'in'], sort: true },
  tree,
  {
    name: 'name',
    type: 'string',
    filter: ['eq', 'contains'],
    sort: true,
    search: true,
  },
  { name: 'size', type: 'number', filter: ['gt', 'blank'], sort: true, aggregate: ['sum'] },
]

export const treeParentColumns = treeColumn({ name: 'parent_id', type: 'number', parent: true })
export const treePathColumns = treeColumn({ name: 'path', type: 'string', path: true })

export const treeParentRows: Row[] = treeNodes.map(([id, parent_id, name, size]) => ({
  id,
  parent_id,
  name,
  size,
}))

const pathOf = (id: number | null): string => {
  const node = treeNodes.find(n => n[0] === id)
  if (!node || node[1] === null) return ''
  const up = pathOf(node[1])
  return up === '' ? String(node[1]) : `${up}/${node[1]}`
}

export const treePathRows: Row[] = treeNodes.map(([id, , name, size]) => ({
  id,
  path: pathOf(id),
  name,
  size,
}))
