# frozen_string_literal: true

module Lattice
  module Grid
    # Keyset conditions. A key is `[name, dir, nulls]`; `at` is the decoded cursor tuple.
    # Nulls go first or last in both directions, as in the reference evaluator.
    module Keyset
      module_function

      # The rows strictly after `at` in the order of `keys`: equal on the first keys, then after on one.
      def after(sql, keys, at, table)
        terms = keys.each_index.filter_map do |i|
          step = step(sql, keys[i], at[i], table)
          Arel::Nodes::Grouping.new(Arel::Nodes::And.new(equal(sql, keys.first(i), at, table) + [step])) if step
        end
        terms.reduce { |a, b| a.or(b) } || Sql::NEVER
      end

      # The rows strictly before `at`.
      def before(sql, keys, at, table)
        after(sql, reverse(keys), at, table)
      end

      # The rows at `at` or after it.
      def at_or_after(sql, keys, at, table)
        after(sql, keys, at, table).or(Arel::Nodes::And.new(equal(sql, keys, at, table)))
      end

      def equal(sql, keys, at, table)
        keys.each_with_index.map { |(name), i| sql.equal(name, at[i], table) }
      end

      def reverse(keys)
        keys.map { |name, dir, nulls| [name, dir == "asc" ? "desc" : "asc", nulls == "first" ? "last" : "first"] }
      end

      # The rows after `value` on one key, or nil when no row comes after it.
      def step(sql, key, value, table)
        name, dir, nulls = key
        return (table[name].not_eq(nil) if nulls == "first") if value.nil?

        node = sql.ordered(name, table)
        bound = sql.value(name, value)
        cmp = dir == "asc" ? node.gt(bound) : node.lt(bound)
        nulls == "last" ? cmp.or(table[name].eq(nil)) : cmp
      end
    end
  end
end
