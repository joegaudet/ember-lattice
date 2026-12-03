# frozen_string_literal: true

module Lattice
  module Grid
    # A RowsRequest that passed the allow-list. Every part is a frozen value object.
    Request = Data.define(:v, :range, :sort, :filter, :search, :group, :aggregate, :pivot, :columns, :count, :tree) do
      include Wire

      # Checks a request (parsed JSON) against the allow-list. This is the trust boundary.
      # It never raises. It returns a Result with the request, or with the errors.
      def self.parse(input, columns:, key: nil)
        parser = Parser.new(columns.first.is_a?(Column) ? columns : Column.list(columns, key: key))
        value = parser.request(input)
        errors = parser.issues.freeze
        Result.new(value: errors.empty? ? value : nil, errors: errors)
      end
    end
  end
end
