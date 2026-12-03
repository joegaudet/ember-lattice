# frozen_string_literal: true

module Lattice
  module Grid
    # Arel nodes for one model. Column names come only from the allow-list. Every value is a bind parameter.
    class Sql
      NEVER = Arel::Nodes::Grouping.new(Arel.sql("1 = 0"))
      STRING = ActiveModel::Type::String.new
      VALUE = ActiveModel::Type::Value.new
      BOOLEAN = ActiveModel::Type::Boolean.new
      # Binary collations: strings sort in code point order, as the protocol needs.
      COLLATIONS = { "postg" => '"C"', "mysql" => "utf8mb4_bin", "trilogy" => "utf8mb4_bin" }.freeze

      attr_reader :table

      def initialize(model, columns)
        @table = model.arel_table
        @types = columns.to_h { |c| [c.name, c.type] }
        @adapter = model.connection_db_config.adapter.to_s
      end

      def postgres?
        @adapter.include?("postg")
      end

      def sqlite?
        @adapter.include?("sqlite")
      end

      # The node as a string. MySQL casts to CHAR, not to TEXT.
      def text(node)
        cast(node, @adapter.match?(/mysql|trilogy/) ? "CHAR" : "TEXT")
      end

      def type(name)
        @types.fetch(name)
      end

      def bind(value, type = VALUE)
        Arel::Nodes::BindParam.new(ActiveRecord::Relation::QueryAttribute.new("lattice", value, type))
      end

      def collated(name, table = @table)
        collation = COLLATIONS.find { |adapter, _| @adapter.include?(adapter) }&.last if type(name) == "string"
        return table[name] unless collation

        Arel::Nodes::InfixOperation.new("COLLATE", table[name], Arel.sql(collation))
      end

      # The column as the protocol compares and sorts it. SQLite keeps dates as text, so it compares Julian days.
      def ordered(name, table = @table)
        return function("julianday", table[name]) if type(name) == "date" && sqlite?

        collated(name, table)
      end

      # A client value as a bind parameter, in the form that `ordered` compares with.
      def value(name, value)
        case type(name)
        when "string" then bind(value, STRING)
        when "boolean" then bind(value, BOOLEAN)
        when "date" then date(bind(Dates.utc_text(value), STRING))
        else number(value)
        end
      end

      def equal(name, value, table = @table)
        value.nil? ? table[name].eq(nil) : ordered(name, table).eq(value(name, value))
      end

      def order(name, dir, nulls, table = @table)
        node = dir == "desc" ? ordered(name, table).desc : ordered(name, table).asc
        nulls == "first" ? node.nulls_first : node.nulls_last
      end

      def function(name, *args)
        Arel::Nodes::NamedFunction.new(name, args)
      end

      private

      def date(node)
        return function("julianday", node) if sqlite?
        return cast(node, "TIMESTAMP") if postgres?

        node
      end

      # Postgres types an untyped parameter from the column, so a fraction or a big integer needs a cast.
      def number(value)
        node = bind(value)
        return node unless postgres?
        return node if value.is_a?(Integer) && value.abs < 2**31

        cast(node, value.is_a?(Integer) ? "BIGINT" : "DOUBLE PRECISION")
      end

      def cast(node, type)
        function("CAST", Arel::Nodes::As.new(node, Arel.sql(type)))
      end
    end
  end
end
