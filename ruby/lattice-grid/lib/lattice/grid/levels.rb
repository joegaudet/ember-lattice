# frozen_string_literal: true

module Lattice
  module Grid
    # Leaf rows. `rows` gives [row, sort tuple] pairs; the tuple comes from the full row, not the projection.
    class LeafLevel
      def initialize(context)
        @context = context
        @sql = context.sql
      end

      def keys
        @context.leaf_keys
      end

      def page
        Pager.new(@context, self).page
      end

      def count
        @context.base.count
      end

      def rows(cond, order, limit, offset)
        rel = @context.base.select(*selects(order))
        rel = rel.where(cond.call(@sql.table)) if cond
        rel = rel.reorder(*order.map { |key| @sql.order(*key) }).limit(limit).offset(offset)
        @context.select_all(rel).map { |row| [cells(row), tuple(row, order)] }
      end

      private

      # The projection. The key column is always in the row.
      def names
        columns = @context.request.columns
        columns ? ([@context.key].compact + columns).uniq : @context.columns.map(&:name)
      end

      def selects(order)
        names.each_with_index.map { |n, i| @sql.table[n].as("c#{i}") } +
          order.each_with_index.map { |(n), i| @sql.table[n].as("s#{i}") } + tree_count
      end

      def tree_count
        @context.tree ? [@context.tree.count.as("n")] : []
      end

      # Tree data adds the child count after the projection.
      def cells(row)
        out = names.each_with_index.to_h { |n, i| [n, @context.cells.cell(n, row["c#{i}"])] }
        out[GROUP_COUNT_KEY] = Integer(row["n"]) if @context.tree
        out
      end

      def tuple(row, order)
        order.each_with_index.map { |(n), i| @context.cells.cell(n, row["s#{i}"]) }
      end
    end

    # Group rows for the column `group.by[keys.length]`, sorted by that column.
    class GroupLevel
      def initialize(context, aggregates)
        @context = context
        @sql = context.sql
        @aggregates = aggregates
        @name = context.request.group.by[context.request.group.keys.size]
      end

      def keys
        item = @context.request.sort.find { |s| s.column == @name }
        [[@name, item&.dir || "asc", item&.nulls || "last"]]
      end

      def page
        Pager.new(@context, self).page
      end

      # The number of groups, with the null group.
      def count
        column = @sql.table[@name]
        @context.model.unscoped.from(@context.base.select(column).group(column), "lattice_groups").count
      end

      def rows(cond, order, limit, offset)
        rel = grouped
        rel = rel.where(cond.call(AggregateSql::ROWS)) if cond
        rel = rel.reorder(*order.map { |key| @sql.order(*key, AggregateSql::ROWS) }).limit(limit).offset(offset)
        @context.select_all(rel).map { |row| group_row(row) }
      end

      private

      def grouped
        column = AggregateSql::ROWS[@name]
        @aggregates.relation([@name]).select(column.as("g"), *@aggregates.selects).group(column)
      end

      def group_row(row)
        value = @context.cells.cell(@name, row["g"])
        [{ @name => value }.merge(@aggregates.cells(row)), [value]]
      end
    end

    # A pivot at the leaf level: one aggregate row.
    class PivotRow
      def initialize(context, aggregates)
        @context = context
        @aggregates = aggregates
      end

      def count
        1
      end

      def page
        row = @context.select_all(@aggregates.relation([]).select(*@aggregates.selects)).first
        MemoryPager.new(@context).page([@aggregates.cells(row)])
      end
    end
  end
end
