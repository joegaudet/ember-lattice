# Lattice

One grid for every collection. Lattice shows lists, feeds, tables, boards and spreadsheets from
one Ember engine, with the full AG Grid feature set under the MIT license.

Lattice is in development. Nothing is on npm yet. The plan and the design decisions are in the
[knowledge base](https://joegaudet.com/ember-lattice/docs/index.html), and the research behind
them is in [docs/research.md](docs/research.md).

Lattice is part of the [Ember Workbench](https://joegaudet.com/ember-workbench/).

## With or without Veneer

[Veneer](https://joegaudet.com/veneer/) is a downstream distribution of Ember. It is optional:
Lattice does not import it, and each example also works on stock Ember. Veneer is not released
yet, so no Veneer package is on npm, RubyGems or PyPI.

### Grid options in the template

Without Veneer (stock Ember):

```gts
import { array, hash } from '@ember/helper'

<template>
  <LatticeGrid
    @data={{orders}}
    @label='Orders'
    @initialState={{hash
      sorting=(array (hash id='total' desc=true))
      columnVisibility=(hash customer=false)
    }}
    as |g|
  >
    <g.Column @id='total' @label='Total' @sortable={{true}} />
  </LatticeGrid>
</template>
```

With Veneer:

<!-- prettier-ignore -->
```gts
<template>
  <LatticeGrid
    @data={{orders}}
    @label='Orders'
    @initialState={{ { sorting: [{ id: 'total', desc: true }], columnVisibility: { customer: false } } }}
    as |g|
  >
    <g.Column @id='total' @label='Total' @sortable={{true}} />
  </LatticeGrid>
</template>
```

The Vite plugin `veneerLiterals()` changes each literal to the `(array)` and `(hash)` calls of the
first example. It does this before Ember compiles the template, so the grid gets the same state.
Before ember-source 7.1, `array` and `hash` are not keywords: use `veneerLiterals({ importHelpers: true })`.
Prettier and Glint do not know the literals yet.

### The first rows from Rails or Django

Without Veneer (stock Ember), the route fetches the first rows from the `render_lattice` action of
the `lattice-grid` gem. `FIRST_PAGE` is a `RowsRequest`, for example
`{ v: 1, range: { start: 0, end: 100 }, sort: [], filter: null, group: { by: [], keys: [] }, aggregate: [] }`.

```ts
const people = fetchDataSource<Person>({ url: '/people/rows', getRowId: row => String(row.id) })
const fetchFirstPage = () => people.getRows(FIRST_PAGE, new AbortController().signal)

export default class PeopleRoute extends Route {
  model() {
    return fetchFirstPage()
  }
}
```

With Veneer, the Rails action (in a controller that includes `Veneer::Rendering`) runs the same
request and sends the response as a prop. The route uses the prop on the first visit, and fetches
on a later visit:

```ruby
def index
  query = Lattice::Grid::Query.new(Person.where(account: current_account), columns: COLUMNS, key: "id")
  render_veneer(props: { people: query.call(FIRST_PAGE) })
end
```

```ts
export default class PeopleRoute extends Route {
  @service declare veneer: VeneerService

  model() {
    return this.veneer.take<RowsResponse<Person>>('people') ?? fetchFirstPage()
  }
}
```

The template is the same: `<LatticeGrid @data={{@model.rows}} @label='People' as |g|>`. In
Django, give the dict of `RowsQuery.respond(FIRST_PAGE, conn)` to
`veneer_django.render(request, {"people": ...})`. The server render of Lattice is not tested yet.
The virtualizer measures the rows and the scroll element with `ResizeObserver`, a browser API.

## Credits

Lattice ports code from TanStack Table and TanStack Virtual (both MIT) into Ember-native code.
See [NOTICE](NOTICE) and [PORT_MAP.md](PORT_MAP.md).
