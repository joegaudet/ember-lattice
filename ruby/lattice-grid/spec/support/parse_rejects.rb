# frozen_string_literal: true

# The requests that the parser must reject, and the error codes it gives.
module ParseRejects
  extend ParseFixtures

  def self.big(size)
    Array.new(size) { |i| i }
  end

  LIMITS = ParseFixtures::LIMITS
  LEAF = ParseFixtures::LEAF
  BASE = ParseFixtures::BASE

  ALLOW_LIST = {
    "an unknown sort column" => [with("sort", [{ "column" => "nope", "dir" => "asc" }]), "unknown_column"],
    "an unknown filter column" => [leaf("nope", "eq", 1), "unknown_column"],
    "an unknown projection column" => [with("columns", ["nope"]), "unknown_column"],
    "an unknown group column" => [with("group", { "by" => ["nope"], "keys" => [] }), "unknown_column"],
    "an op that the column does not allow" => [leaf("secret", "eq", "x"), "op_not_allowed"],
    "a text op on a column that does not allow it" => [leaf("dept", "contains", "x"), "op_not_allowed"],
    "a number as a string" => [leaf("salary", "gt", "10"), "invalid"],
    "a value on blank" => [where("column" => "name", "op" => "blank", "value" => 1), "unknown_key"],
    "a null value" => [leaf("name", "eq", nil), "invalid"],
    "a NaN" => [leaf("salary", "gt", Float::NAN), "invalid"],
    "an infinite number" => [leaf("salary", "gt", Float::INFINITY), "invalid"],
    "an aggregate fn that the column does not allow" => [aggregate("min"), "aggregate_not_allowed"],
    "an aggregate on a column with no aggregates" => [aggregate("count", column: "secret"), "aggregate_not_allowed"],
    "an unknown aggregate fn" => [aggregate("eval"), "invalid"],
    "a sort that the column does not allow" => [with("sort", [{ "column" => "secret", "dir" => "asc" }]),
                                                "not_sortable"],
    "a group that the column does not allow" => [with("group", { "by" => ["name"], "keys" => [] }), "not_groupable"],
    "a pivot that the column does not allow" => [with("pivot", { "by" => ["name"], "values" => [] }),
                                                 "not_groupable"],
    "more keys than group columns" => [with("group", { "by" => ["dept"], "keys" => %w[a b] }), "too_many_keys"],
    "a group key of the wrong type" => [with("group", { "by" => ["dept"], "keys" => [7] }), "invalid"],
    "a duplicate output key" => [with("aggregate", [{ "column" => "salary", "fn" => "sum", "as" => "x" },
                                                    { "column" => "salary", "fn" => "avg", "as" => "x" }]), "invalid"]
  }.merge(
    ["__proto__", "constructor", "prototype", "$count", "a b", "", "ok\nDROP", "x" * 65]
      .to_h { |as| ["the output key #{as.inspect}", [aggregate("sum", as), "invalid"]] },
    %w[__proto__ constructor toString hasOwnProperty send object_id class]
      .to_h { |c| ["the column name #{c}", [leaf(c, "eq", 1), "unknown_column"]] }
  ).freeze

  RANGES = [
    { "start" => 5, "end" => 2 }, { "start" => -1, "end" => 2 }, { "start" => 0.5, "end" => 2 },
    { "start" => 0, "end" => LIMITS[:maxPage] + 1 }, { "limit" => 0 }, { "after" => "a", "before" => "b", "limit" => 5 }
  ].to_h { |r| ["the range #{r}", [with("range", r), "bad_range"]] }.merge(
    "a range with both forms" => [with("range", { "start" => 0, "end" => 1, "limit" => 3 }), "unknown_key"]
  ).freeze

  HOSTILE = {
    "the wrong version" => [with("v", 2), "invalid"],
    "a __proto__ key" => [with("__proto__", { "polluted" => true }), "unknown_key"],
    "a constructor key" => [with("constructor", { "prototype" => { "x" => 1 } }), "unknown_key"],
    "a __proto__ key in a leaf" => [where(LEAF.merge("__proto__" => { "polluted" => true })), "unknown_key"],
    "a missing filter" => [BASE.except("filter"), "invalid"],
    "a null search" => [with("search", nil), "invalid"],
    "null nulls" => [with("sort", [{ "column" => "id", "dir" => "asc", "nulls" => nil }]), "invalid"],
    "a filter too deep" => [where(nest_not(LEAF, LIMITS[:maxFilterDepth])), "too_deep"],
    "a filter 100000 levels deep" => [where(nest_not(LEAF, 100_000)), "too_deep"],
    "too many values in one filter" => [where("op" => "or", "nodes" => [leaf("id", "in", big(501))["filter"]] * 2),
                                        "too_long"],
    "an in list too long" => [leaf("id", "in", big(LIMITS[:maxList] + 1)), "too_long"],
    "too many filter nodes" => [where("op" => "or", "nodes" => [LEAF] * LIMITS[:maxList]), "too_long"],
    "too many sort items" => [with("sort", [{ "column" => "id", "dir" => "asc" }] * (LIMITS[:maxSort] + 1)),
                              "too_long"],
    "a value too long" => [leaf("name", "eq", "x" * (LIMITS[:maxString] + 1)), "too_long"],
    "a search too long" => [with("search", "x" * (LIMITS[:maxSearch] + 1)), "too_long"],
    "a cursor too long" => [with("range", { "after" => "x" * (LIMITS[:maxCursor] + 1), "limit" => 1 }), "too_long"],
    "a search too long in UTF-16 units" => [with("search", "\u{1F600}" * ((LIMITS[:maxSearch] / 2) + 1)), "too_long"],
    "an empty and" => [where("op" => "and", "nodes" => []), "invalid"],
    "an empty in" => [leaf("id", "in", []), "invalid"]
  }.freeze

  STRINGS = { "NUL" => "a\u0000b", "a high surrogate" => "a\xED\xA0\x80b", "a low surrogate" => "a\xED\xB0\x80",
              "invalid UTF-8" => "\xFF" }.flat_map do |kind, text|
    strings(text.dup.force_encoding("UTF-8")).map { |place, input| ["#{kind} in the #{place}", [input, "bad_string"]] }
  end.to_h.freeze

  DATES = ParseFixtures::BAD_DATES.to_h { |d| ["the date #{d.inspect}", [leaf("hired", "lt", d), "invalid"]] }.freeze

  ALL = [ALLOW_LIST, RANGES, HOSTILE, STRINGS, DATES].reduce(:merge).freeze
end
