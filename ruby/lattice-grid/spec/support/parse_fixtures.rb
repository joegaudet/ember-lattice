# frozen_string_literal: true

# The fixtures of the parser spec: a port of packages/protocol/tests/parse.test.ts as tables.
module ParseFixtures
  LIMITS = Lattice::Grid::LIMITS
  ALLOW = [
    { name: "id", type: :number, key: true, filter: %i[eq in], sort: true },
    { name: "name", type: :string, filter: %i[eq contains blank in], sort: true, search: true },
    { name: "dept", type: :string, filter: %i[eq], sort: true, group: true, aggregate: %i[count first] },
    { name: "salary", type: :number, filter: %i[gt between], sort: true, aggregate: %i[sum avg max] },
    { name: "hired", type: :date, filter: %i[inRange lt], sort: true },
    { name: "secret", type: :string }
  ].freeze
  BASE = { "v" => 1, "range" => { "start" => 0, "end" => 10 }, "sort" => [], "filter" => nil,
           "group" => { "by" => [], "keys" => [] }, "aggregate" => [] }.freeze

  module_function

  def with(key, value)
    BASE.merge(key => value)
  end

  def where(filter)
    with("filter", filter)
  end

  def leaf(column, operator, value)
    where("column" => column, "op" => operator, "value" => value)
  end

  def nest_not(node, times)
    times.times { node = { "op" => "not", "node" => node } }
    node
  end

  def aggregate(function, as = nil, column: "salary")
    with("aggregate", [{ "column" => column, "fn" => function, "as" => as }.compact])
  end

  # A bad string in each of the 8 places that the protocol names.
  def strings(bad)
    {
      "value" => leaf("name", "eq", bad), "in-list" => leaf("name", "in", ["ok", bad]),
      "search" => with("search", bad), "after" => with("range", { "after" => bad, "limit" => 1 }),
      "before" => with("range", { "before" => bad, "limit" => 1 }),
      "group key" => with("group", { "by" => ["dept"], "keys" => [bad] }),
      "as" => aggregate("sum", "a#{bad}"), "column name" => with("sort", [{ "column" => "name#{bad}", "dir" => "asc" }])
    }
  end

  FULL = BASE.merge(
    "range" => { "after" => "abc", "limit" => 50 },
    "sort" => [{ "column" => "salary", "dir" => "desc", "nulls" => "first" }],
    "filter" => {
      "op" => "and",
      "nodes" => [
        { "column" => "name", "op" => "contains", "value" => "a" },
        { "op" => "not", "node" => { "column" => "name", "op" => "blank" } },
        { "column" => "salary", "op" => "between", "value" => [1, 2] },
        { "column" => "hired", "op" => "inRange", "value" => %w[2020-01-01 2021-01-01] },
        { "op" => "or", "nodes" => [{ "column" => "id", "op" => "in", "value" => [1, 2, 3] }] }
      ]
    },
    "search" => "ann", "group" => { "by" => ["dept"], "keys" => [] },
    "aggregate" => [{ "column" => "salary", "fn" => "sum", "as" => "total_salary" }],
    "pivot" => { "by" => ["dept"], "values" => [{ "column" => "salary", "fn" => "max" }] },
    "columns" => %w[name salary], "count" => true
  ).freeze

  LEAF = { "column" => "name", "op" => "eq", "value" => "a" }.freeze

  ACCEPT = {
    "the minimal request" => BASE,
    "null group keys" => with("group", { "by" => ["dept"], "keys" => [nil] }),
    "symbol keys from Ruby callers" => BASE.transform_keys(&:to_sym),
    "a filter at the depth limit" => where(nest_not(LEAF, LIMITS[:maxFilterDepth] - 1)),
    "a valid surrogate pair" => leaf("name", "eq", "a\u{1F600}b")
  }.merge(
    %w[2000-02-29 2024-02-29 2020-04-30 2020-12-31 2020-01-01T23:59:59.999999999Z 2020-01-01T24:00Z
       2020-01-01T24:00:00.000Z 2020-01-01T12:00:00-23:59 0001-01-01 9999-12-31 9999-12-31T23:59:59.999Z]
      .to_h { |d| ["the date #{d}", leaf("hired", "lt", d)] }
  ).freeze

  BAD_DATES = %w[2020-02-30 2021-02-29 1900-02-29 2020-04-31 2020-06-31 2020-01-32 2020-00-10 2020-13-01
                 2020-01-00 2020-01-01T25:00:00Z 2020-01-01T24:00:01Z 2020-01-01T24:01Z 2020-01-01T24:00:00.5Z
                 2020-01-01T12:60:00Z 2020-01-01T12:00:60Z 2020-01-01T12:00:00+24:00 2020-01-01T12:00:00+05:60
                 2021-02-29T00:00:00Z 0000-01-01 0000-06-01T00:00:00Z 10000-01-01 +002020-01-01 2020-01-01\n
                 yesterday].freeze
end
