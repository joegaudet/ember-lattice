# frozen_string_literal: true

module Lattice
  module Grid
    # The rules for tree data: the path of row keys to the parent row. Not with group, pivot or aggregate.
    class Parser
      private

      # The tree of the request, or nil. `parts` and `optional` are the other parts of the request.
      def tree_part(hash, parts, optional)
        return unless hash.key?("tree")

        tree = tree(hash["tree"], parts[:group], parts[:aggregate], optional[:pivot])
        none?(tree) ? nil : tree
      end

      def tree(input, group, aggregate, pivot)
        hash = obj(input, "tree", %w[keys])
        return NONE if none?(hash)

        column = tree_column
        return NONE if none?(column)
        if flat?(group, aggregate, pivot)
          return err("tree", "invalid", "tree data cannot have group, pivot or aggregate")
        end

        tree_keys(get(hash, "keys"), @columns.values.find(&:key).type, column.path)
      end

      # The parent or path column, when the allow-list also has a key column.
      def tree_column
        column = @columns.values.find { |c| c.parent || c.path }
        return column if column && @key

        err("tree", "invalid", "tree data needs a key column and a parent or path column")
      end

      # True when the request has a group, a pivot or an aggregate.
      def flat?(group, aggregate, pivot)
        (!none?(group) && group.by.any?) || !pivot.nil? || (!none?(aggregate) && aggregate.any?)
      end

      def tree_keys(input, type, path_mode)
        if Kind.of?(input, Array) && input.size > LIMITS[:maxTreeDepth]
          return err("tree.keys", "too_deep", "tree depth is at most #{LIMITS[:maxTreeDepth]}")
        end

        items = list(input, "tree.keys", LIMITS[:maxTreeDepth])
        return NONE if none?(items)

        out = items.each_with_index.map { |k, i| tree_key(k, type, path_mode, "tree.keys[#{i}]") }
        none?(*out) ? NONE : Tree.new(keys: out.freeze)
      end

      # A number key is an integer, so each port writes it in a path the same way.
      def tree_key(input, type, path_mode, path)
        value = scalar(input, type, path)
        return value if none?(value)
        return Kind.safe_int(value) || err(path, "invalid", "must be an integer") if Kind.of?(value, Numeric)
        if path_mode && Kind.string?(value) && value.include?(TREE_PATH_SEPARATOR)
          return err(path, "invalid", %(must not contain "#{TREE_PATH_SEPARATOR}"))
        end

        value
      end
    end
  end
end
