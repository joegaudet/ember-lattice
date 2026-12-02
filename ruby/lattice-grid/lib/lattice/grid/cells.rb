# frozen_string_literal: true

require "bigdecimal"
require "json"

module Lattice
  module Grid
    # Turns database values into protocol JSON values, and reads and writes cursors.
    class Cells
      # A decoded cursor value fits the type of its sort column.
      FITS = {
        "string" => ->(v) { Kind.string?(v) && !Kind.bad_string?(v) },
        "number" => ->(v) { !Kind.number(v).nil? },
        "boolean" => ->(v) { Kind.boolean?(v) },
        "date" => ->(v) { Dates.valid?(v) }
      }.freeze

      def initialize(model, columns)
        @model = model
        @types = columns.to_h { |c| [c.name, c.type] }
      end

      # The JSON value of a raw database value of a column.
      def cell(name, raw)
        return if raw.nil?

        case @types.fetch(name)
        when "number" then number(raw)
        when "boolean" then ActiveModel::Type::Boolean.new.cast(raw)
        when "date" then date(@model.type_for_attribute(name).deserialize(raw))
        else raw.to_s
        end
      end

      # The JSON value of an aggregate.
      def aggregate(agg, raw)
        %w[sum avg count].include?(agg.fn) ? number(raw) : cell(agg.column, raw)
      end

      # A number as JavaScript gives it: a whole value is an Integer.
      def number(raw)
        return if raw.nil?
        return raw if Kind.of?(raw, Integer)

        float = (Kind.string?(raw) ? BigDecimal(raw) : raw).to_f
        float.finite? && float == float.floor && float.abs < 2**53 ? float.to_i : float
      end

      # The cursor is the JSON tuple of the sort values of a row.
      def encode(tuple)
        JSON.generate(tuple)
      end

      # Decodes a cursor, and checks each value against the type of its sort column.
      def decode(cursor, names, path)
        tuple = parse(cursor)
        return tuple if Kind.of?(tuple, Array) && tuple.size == names.size && tuple.each_with_index.all? do |v, i|
          fits?(v, names[i])
        end

        raise Failure, Issue.new(path: path, code: "bad_cursor", message: "bad cursor")
      end

      private

      def parse(cursor)
        JSON.parse(cursor, max_nesting: 2)
      rescue JSON::ParserError
        nil
      end

      def fits?(value, name)
        value.nil? || FITS.fetch(@types.fetch(name)).call(value)
      end

      def date(value)
        case value
        when Date then value.iso8601
        when Time, DateTime then value.to_time.utc.iso8601(3)
        else value&.to_s
        end
      end
    end
  end
end
