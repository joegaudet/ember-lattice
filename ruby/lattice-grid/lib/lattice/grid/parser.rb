# frozen_string_literal: true

module Lattice
  module Grid
    # A port of `parseRowsRequest` in packages/protocol/src/parse.ts. It never raises. NONE is the
    # TypeScript `undefined`. The rules are in parser/*.rb.
    class Parser
      NONE = Object.new.freeze
      BAD_STRING = "must not contain U+0000 or a lone surrogate"

      attr_reader :issues

      def initialize(columns)
        @columns = columns.to_h { |c| [c.name, c] }
        @key = columns.any?(&:key)
        @issues = []
        @nodes = 0
        @values = 0
        @stopped = false
      end

      private

      def err(path, code, message)
        @issues << Issue.new(path: path, code: code, message: message) if @issues.size < LIMITS[:maxErrors]
        NONE
      end

      # Postgres cannot store U+0000 in text, and Ruby and Python reject a lone surrogate.
      def nul(path)
        err(path, "bad_string", BAD_STRING)
      end

      def none?(*values)
        values.any? { |v| NONE.equal?(v) }
      end

      # A copy of a Hash with String keys, or nil. A key that is not a String or a Symbol becomes "?".
      def rec(input)
        return unless Kind.of?(input, Hash)

        input.each_pair.to_h { |k, v| [key_name(k), v] }
      end

      def key_name(key)
        name = Kind.of?(key, Symbol) ? key.to_s : key
        Kind.string?(name) ? name.scrub : "?"
      end

      def get(hash, key)
        hash.fetch(key, NONE)
      end

      # A Hash with only the given keys, or NONE.
      def obj(input, path, keys)
        hash = rec(input)
        return err(path, "invalid", "must be an object") unless hash

        (hash.keys - keys).each do |k|
          err(path.empty? ? k : "#{path}.#{k}", "unknown_key", %(unknown key "#{k}"))
        end
        hash
      end

      def list(input, path, max, min = 0)
        return err(path, "invalid", "must be an array") unless Kind.of?(input, Array)
        return err(path, "too_long", "at most #{max} items") if input.size > max
        return err(path, "invalid", "at least #{min} items") if input.size < min

        input
      end

      def str(input, path, max)
        return err(path, "invalid", "must be a string") unless Kind.string?(input)

        checked_string(input, path, max)
      end

      # The length check, then the bad string check, as in the TypeScript parser.
      def checked_string(input, path, max)
        return err(path, "too_long", "at most #{max} characters") if Kind.js_length(input) > max
        return nul(path) if Kind.bad_string?(input)

        String.new(input).freeze
      end

      # The element of `allowed` that equals `value`, or nil.
      def pick(value, allowed)
        allowed.find { |a| a == value } if Kind.string?(value)
      end

      def column(input, path)
        name = str(input, path, LIMITS[:maxString])
        return NONE if none?(name)

        @columns.fetch(name) { err(path, "unknown_column", %(unknown column "#{name}")) }
      end

      # A value of the column type. nil only when `nullable`.
      def scalar(input, type, path, nullable: false)
        return nil if nullable && input.nil?

        value = typed(input, type)
        return err(path, "invalid", "must be a #{type}") if value.nil?
        return checked_string(value, path, LIMITS[:maxString]) if Kind.string?(value)

        value
      end

      # The value when it has the column type, else nil.
      def typed(input, type)
        case type
        when "string" then input if Kind.string?(input)
        when "number" then Kind.number(input)
        when "boolean" then input if Kind.boolean?(input)
        else input if Dates.valid?(input)
        end
      end
    end
  end
end

require_relative "parser/request_rules"
require_relative "parser/filter_rules"
require_relative "parser/group_rules"
require_relative "parser/tree_rules"
