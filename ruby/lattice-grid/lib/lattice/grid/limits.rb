# frozen_string_literal: true

module Lattice
  # The protocol constants and the rules that they share.
  module Grid
    # Hard limits on a request. They are the same as LIMITS in packages/protocol/src/limits.ts.
    LIMITS = {
      maxFilterDepth: 16,
      maxFilterNodes: 256,
      maxFilterValues: 1000,
      maxList: 1000,
      maxSort: 16,
      maxGroupBy: 16,
      maxPage: 10_000,
      maxString: 1024,
      maxSearch: 256,
      maxCursor: 4096,
      maxPivotValues: 200,
      maxTreeDepth: 16,
      maxErrors: 50
    }.freeze

    FILTER_OPS = %w[eq ne lt lte gt gte in notIn contains startsWith endsWith blank notBlank between inRange]
                 .map(&:freeze).freeze
    AGGREGATE_FNS = %w[sum avg min max count first last].map(&:freeze).freeze
    COLUMN_TYPES = %w[string number boolean date].map(&:freeze).freeze
    GROUP_COUNT_KEY = "$count"
    TREE_PATH_SEPARATOR = "/"
    RESERVED_NAMES = %w[__proto__ constructor prototype].freeze
    IDENTIFIER = /\A[A-Za-z_][A-Za-z0-9_]*\z/

    SCALAR_OPS = %w[eq ne lt lte gt gte contains startsWith endsWith].freeze
    TEXT_OPS = %w[contains startsWith endsWith].freeze
    ORDER_OPS = %w[lt lte gt gte between].freeze

    module_function

    # True when the op makes sense for the column type.
    def op_fits_type?(operator, type)
      return type == "string" if TEXT_OPS.include?(operator)
      return type == "date" if operator == "inRange"
      return type != "boolean" if ORDER_OPS.include?(operator)

      true
    end

    def aggregate_fits_type?(function, type)
      %w[sum avg].include?(function) ? type == "number" : true
    end
  end
end
