# frozen_string_literal: true

module Lattice
  module Grid
    # Aggregates and `$count`. They read a subquery, `lattice_rows`, over the request scope.
    # `first` and `last` read FIRST_VALUE window columns of that subquery.
    class AggregateSql
      ROWS = Arel::Table.new("lattice_rows")
      FIRST_LAST = %w[first last].freeze

      def initialize(context, pivot)
        @context = context
        @sql = context.sql
        @pivot = pivot
      end

      # The subquery. `partition` names the group columns of the `first` and `last` windows.
      def relation(partition)
        inner = @context.base.select(*inner_columns.map { |n| @sql.table[n] }, *all_windows(partition))
        @context.model.unscoped.from(inner, ROWS.name)
      end

      # The aggregates, `$count` and the pivot cells.
      def selects
        aggregate_selects + [@sql.function("COUNT", Arel.star).as("n")] + @pivot.selects(self)
      end

      # The output of `selects`.
      def cells(row)
        aggregate_cells(row).merge(GROUP_COUNT_KEY => @context.cells.number(row["n"])).merge(@pivot.cells(row))
      end

      # The aggregates over the whole scope.
      def total
        aggregate_cells(@context.select_all(relation([]).select(*aggregate_selects)).first)
      end

      # One aggregate over `lattice_rows`, for the rows that match `cond` when it is given.
      # Postgres uses FILTER (WHERE cond); other databases use CASE.
      def node(agg, index, prefix, cond = nil)
        expr = input(agg, index, prefix)
        fn = FIRST_LAST.include?(agg.fn) ? "MIN" : agg.fn.upcase
        return @sql.function(fn, expr) unless cond
        return @sql.function(fn, expr).filter(cond) if @sql.postgres?

        @sql.function(fn, Arel::Nodes::Case.new.when(cond).then(expr))
      end

      private

      def aggregates
        @context.request.aggregate
      end

      def aggregate_selects
        aggregates.each_with_index.map { |agg, i| node(agg, i, "w").as("a#{i}") }
      end

      def aggregate_cells(row)
        aggregates.each_with_index.to_h { |agg, i| [agg.key, @context.cells.aggregate(agg, row["a#{i}"])] }
      end

      def inner_columns
        (@context.request.group.by + aggregates.map(&:column) + @pivot.by + @pivot.values.map(&:column)).uniq
      end

      def all_windows(partition)
        windows(aggregates, partition, "w") + windows(@pivot.values, partition + @pivot.by, "v")
      end

      def windows(list, partition, prefix)
        list.each_with_index.filter_map do |agg, i|
          window(agg, partition).as("#{prefix}#{i}") if FIRST_LAST.include?(agg.fn)
        end
      end

      # FIRST_VALUE in the leaf order. `last` is FIRST_VALUE in the reverse order.
      def window(agg, partition)
        window = Arel::Nodes::Window.new
        window.partition(*partition.map { |n| @sql.table[n] }) if partition.any?
        order = window_order(agg)
        window.order(*order) if order.any?
        @sql.function("FIRST_VALUE", @sql.table[agg.column]).over(window)
      end

      def window_order(agg)
        keys = agg.fn == "last" ? Keyset.reverse(@context.leaf_keys) : @context.leaf_keys
        keys.map { |key| @sql.order(*key) }
      end

      def input(agg, index, prefix)
        return ROWS["#{prefix}#{index}"] if FIRST_LAST.include?(agg.fn)

        %w[min max].include?(agg.fn) ? @sql.collated(agg.column, ROWS) : ROWS[agg.column]
      end
    end
  end
end
