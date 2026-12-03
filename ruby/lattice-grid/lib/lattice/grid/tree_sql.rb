# frozen_string_literal: true

module Lattice
  module Grid
    # Tree data as Arel nodes: the scope of one level and the child count of each row. The semantics are
    # in `treeLevel` in packages/protocol/src/evaluate.ts. `Column.list` permits only one parent or path column.
    class TreeSql
      CHILD = "lattice_child"

      def initialize(context)
        @context = context
        @sql = context.sql
        @keys = context.request.tree.keys
        @key = context.key
        @parent = context.columns.find(&:parent)&.name
        @path = context.columns.find(&:path)&.name unless @parent
      end

      # The rows of the level.
      def level
        return @sql.equal(@path, @keys.join(TREE_PATH_SEPARATOR)) if @path

        Arel::Nodes::And.new([@sql.equal(@parent, @keys.last), *chain])
      end

      # The number of direct children of the outer row that match the filter and the quick search, in
      # the caller scope. The subquery reads the table as CHILD. The `IN` list reads the table by its
      # own name, so the filter SQL binds to that inner table and the correlation binds to the outer row.
      def count
        child = @sql.table.alias(CHILD)
        query = Arel::SelectManager.new(child).project(Arel.star.count).where(correlation(child))
        Arel::Nodes::Grouping.new(query.where(child[@key].in(matched)).ast)
      end

      private

      def matched
        @context.matched.select(@sql.table[@key]).arel
      end

      # Each key is a row of the caller scope whose parent is the key before it. The filter does not
      # apply to the ancestors. The subqueries have no correlation, so the table name binds to them.
      def chain
        @keys.each_with_index.map do |k, i|
          parent = i.zero? ? nil : @keys[i - 1]
          @context.caller_scope.where(@sql.equal(@key, k)).where(@sql.equal(@parent, parent)).arel.exists
        end
      end

      # Arel writes Concat as `||`, and as CONCAT() on MySQL.
      def correlation(child)
        return child[@parent].eq(@sql.table[@key]) if @parent

        prefix = @keys.map { |k| "#{k}#{TREE_PATH_SEPARATOR}" }.join
        child[@path].eq(Arel::Nodes::Concat.new(@sql.bind(prefix, Sql::STRING), @sql.text(@sql.table[@key])))
      end
    end
  end
end
