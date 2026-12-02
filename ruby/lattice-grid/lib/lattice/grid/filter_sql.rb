# frozen_string_literal: true

module Lattice
  module Grid
    # The filter tree and the quick search as Arel nodes. SQL three-valued logic gives the protocol rules
    # for null: a comparison with null is unknown, and only a true result keeps a row.
    class FilterSql
      COMPARE = { "eq" => :eq, "ne" => :not_eq, "lt" => :lt, "lte" => :lteq, "gt" => :gt, "gte" => :gteq }.freeze
      LISTS = { "in" => :in, "notIn" => :not_in }.freeze
      LIKE = { "contains" => "%%%s%%", "startsWith" => "%s%%", "endsWith" => "%%%s" }.freeze

      def initialize(sql)
        @sql = sql
      end

      def filter(node)
        case node
        when Logic then logic(node)
        when Not then Arel::Nodes::Not.new(Arel::Nodes::Grouping.new(filter(node.node)))
        else leaf(node)
        end
      end

      # A case-insensitive substring match on the search columns.
      def search(term, names)
        names.map { |n| like(n, "contains", term) }.reduce { |a, b| a.or(b) } || Sql::NEVER
      end

      private

      def logic(node)
        parts = node.nodes.map { |n| filter(n) }
        return Arel::Nodes::Grouping.new(Arel::Nodes::And.new(parts)) if node.op == "and"

        parts.reduce { |a, b| a.or(b) }
      end

      def leaf(node)
        op = node.op
        return compare(node, COMPARE[op]) if COMPARE.key?(op)
        return list(node, LISTS[op]) if LISTS.key?(op)
        return like(node.column, op, node.value) if LIKE.key?(op)

        blank_or_range(node)
      end

      def blank_or_range(node)
        case node.op
        when "blank" then blank(node.column)
        when "notBlank" then Arel::Nodes::Not.new(blank(node.column))
        else range(node)
        end
      end

      def compare(node, method)
        @sql.ordered(node.column).public_send(method, @sql.value(node.column, node.value))
      end

      def list(node, method)
        @sql.ordered(node.column).public_send(method, node.value.map { |v| @sql.value(node.column, v) })
      end

      # `between` includes both ends; `inRange` excludes the end.
      def range(node)
        column = @sql.ordered(node.column)
        low, high = node.value.map { |v| @sql.value(node.column, v) }
        upper = node.op == "between" ? column.lteq(high) : column.lt(high)
        Arel::Nodes::Grouping.new(Arel::Nodes::And.new([column.gteq(low), upper]))
      end

      # On a string column, blank is null or the empty string. On other columns, it is null.
      def blank(name)
        column = @sql.table[name]
        return Arel::Nodes::Grouping.new(column.eq(nil)) unless @sql.type(name) == "string"

        column.eq(nil).or(column.eq(@sql.bind("", Sql::STRING)))
      end

      # LOWER(column) LIKE LOWER(pattern) ESCAPE '\'. `%`, `_` and `\` in the value are literal characters.
      def like(name, operator, text)
        pattern = format(LIKE.fetch(operator), text.gsub(/[\\%_]/) { |c| "\\#{c}" })
        lower = @sql.function("LOWER", @sql.table[name])
        lower.matches(@sql.function("LOWER", @sql.bind(pattern, Sql::STRING)), "\\", true)
      end
    end
  end
end
