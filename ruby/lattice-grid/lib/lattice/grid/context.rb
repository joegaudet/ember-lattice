# frozen_string_literal: true

module Lattice
  module Grid
    # The state of one request: the model, the allow-list, the SQL and cell helpers, and the request.
    class Context
      attr_reader :model, :columns, :key, :sql, :cells, :request

      def initialize(scope, columns, request)
        @scope = scope
        @model = scope.klass
        @columns = columns
        @key = columns.find(&:key)&.name
        @sql = Sql.new(@model, columns)
        @cells = Cells.new(@model, columns)
        @request = request
      end

      # The scope of the request: the filter, the quick search, the group keys and the tree level.
      def base
        @base ||= with_tree(with_keys(matched))
      end

      # The caller scope with the filter and the quick search.
      def matched
        @matched ||= with_search(with_filter(caller_scope))
      end

      # The caller's conditions stay; the order, the select, the limit and the offset go.
      def caller_scope
        @scope.unscope(:order, :select, :limit, :offset)
      end

      def tree
        @tree ||= request.tree && TreeSql.new(self)
      end

      # The leaf order: the request sort, then the key.
      def leaf_keys
        keys = request.sort.map { |s| [s.column, s.dir, s.nulls || "last"] }
        key ? keys + [[key, "asc", "last"]] : keys
      end

      def group_level?
        request.group.keys.size < request.group.by.size
      end

      def exists?(cond)
        base.where(cond).exists?
      end

      def select_all(relation)
        return model.connection.select_all(relation, "Lattice").to_a unless model.respond_to?(:with_connection)

        model.with_connection { |c| c.select_all(relation, "Lattice").to_a }
      end

      private

      def with_filter(rel)
        request.filter ? rel.where(FilterSql.new(sql).filter(request.filter)) : rel
      end

      def with_search(rel)
        term = request.search
        return rel if term.nil? || term.empty?

        names = columns.select { |c| c.search && c.type == "string" }.map(&:name)
        rel.where(FilterSql.new(sql).search(term, names))
      end

      def with_tree(rel)
        tree ? rel.where(tree.level) : rel
      end

      def with_keys(rel)
        by = request.group.by
        request.group.keys.each_with_index.reduce(rel) { |r, (k, i)| r.where(sql.equal(by[i], k)) }
      end
    end
  end
end
