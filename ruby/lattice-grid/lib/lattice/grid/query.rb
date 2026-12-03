# frozen_string_literal: true

module Lattice
  module Grid
    # Answers a RowsRequest from an ActiveRecord relation, with the semantics of the reference evaluator
    # (packages/protocol/src/evaluate.ts). The relation is the scope: keep tenant conditions in it.
    #
    #   Lattice::Grid::Query.new(Person.where(account: current_account), columns: COLUMNS, key: "id").call(params)
    #
    # `call` returns a RowsResponse Hash, or `{ errors: [...] }` when the request is bad.
    class Query
      def initialize(scope, columns:, key: nil)
        @scope = scope
        @columns = columns.first.is_a?(Column) ? columns : Column.list(columns, key: key)
      end

      # `input` is a parsed JSON request (a Hash), or a Request.
      def call(input)
        request = parse(input)
        return request unless Kind.of?(request, Request)

        Run.new(Context.new(@scope, @columns, request)).response
      rescue Failure => e
        self.class.errors([e.issue])
      end

      def self.errors(issues)
        { errors: issues.map(&:to_h) }
      end

      private

      def parse(input)
        return input if Kind.of?(input, Request)

        result = Request.parse(input, columns: @columns)
        result.ok? ? result.value : self.class.errors(result.errors)
      end
    end

    # The work for one request: the level rows, then the response fields.
    class Run
      def initialize(context)
        @context = context
        @request = context.request
        @pivot = PivotSql.new(context)
        @aggregates = AggregateSql.new(context, @pivot)
      end

      def response
        @pivot.combos
        page = level.page
        out = { rows: page.rows }
        out[:cursor] = page.cursor if page.cursor
        out[:count] = page.known || level.count if @request.count || page.last
        out.merge(extras)
      end

      private

      def level
        @level ||= if @context.group_level? then GroupLevel.new(@context, @aggregates)
                   elsif @request.pivot then PivotRow.new(@context, @aggregates)
                   else LeafLevel.new(@context)
                   end
      end

      def extras
        out = {}
        out[:pivotColumns] = @pivot.columns if @request.pivot
        out[:total] = @aggregates.total if @request.aggregate.any?
        out
      end
    end
  end
end
