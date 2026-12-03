# frozen_string_literal: true

module Lattice
  module Grid
    # The pivot: its keys in the scope, its columns, and one aggregate cell for each key and value.
    class PivotSql
      def initialize(context)
        @context = context
        @sql = context.sql
        @pivot = context.request.pivot
      end

      def by
        @pivot ? @pivot.by : []
      end

      def values
        @pivot ? @pivot.values : []
      end

      # Every pivot key in the scope, sorted ascending with nulls last. Above LIMITS[:maxPivotValues] it
      # raises `pivot_too_wide`, before any pivot SQL is built.
      def combos
        return [] unless @pivot

        @combos ||= read_combos
      end

      def selects(aggregates)
        combos.each_with_index.flat_map do |combo, c|
          cond = match(combo)
          values.each_with_index.map { |agg, j| aggregates.node(agg, j, "v", cond).as("p#{c}_#{j}") }
        end
      end

      def cells(row)
        combos.each_with_index.with_object({}) do |(combo, c), out|
          values.each_with_index { |agg, j| out[field(combo, agg)] = @context.cells.aggregate(agg, row["p#{c}_#{j}"]) }
        end
      end

      def columns
        combos.flat_map { |combo| values.map { |agg| { field: field(combo, agg), keys: combo, value: agg.key } } }
      end

      private

      def read_combos
        rows = @context.select_all(combos_relation.limit(LIMITS[:maxPivotValues] + 1))
        too_wide if rows.size > LIMITS[:maxPivotValues]

        rows.map { |row| by.each_with_index.map { |n, i| @context.cells.cell(n, row["k#{i}"]) } }
      end

      def combos_relation
        columns = by.map { |n| @sql.table[n] }
        @context.base.select(*columns.each_with_index.map { |c, i| c.as("k#{i}") })
                .group(*columns).reorder(*by.map { |n| @sql.order(n, "asc", "last") })
      end

      def too_wide
        count = @context.model.unscoped.from(combos_relation.unscope(:order), "lattice_pivot").count
        message = "#{count} distinct pivot values; at most #{LIMITS[:maxPivotValues]}"
        raise Failure, Issue.new(path: "pivot", code: "pivot_too_wide", message: message)
      end

      def match(combo)
        parts = by.each_with_index.map { |n, i| @sql.equal(n, combo[i], AggregateSql::ROWS) }
        Arel::Nodes::Grouping.new(Arel::Nodes::And.new(parts))
      end

      # The compact JSON array of the keys and the value key, as JavaScript writes it.
      def field(combo, agg)
        Json.generate(combo + [agg.key])
      end
    end
  end
end
