# frozen_string_literal: true

module Lattice
  module Grid
    # One error in a request. `code` is a protocol IssueCode.
    Issue = Data.define(:path, :code, :message)

    # A request that the query rejects after the parser: a bad cursor, or a pivot that is too wide.
    class Failure < StandardError
      attr_reader :issue

      def initialize(issue)
        @issue = issue
        super(issue.message)
      end
    end

    # The output of Request.parse: a value, or a list of errors.
    Result = Data.define(:value, :errors) do
      def ok?
        errors.empty?
      end
    end

    # Gives a protocol value back as plain JSON data. It leaves out absent optional keys.
    module Wire
      def to_h
        self.class.members.each_with_object({}) do |member, out|
          value = public_send(member)
          out[member.to_s] = Wire.plain(value) unless value.nil? && member != :filter
        end
      end

      def self.plain(value)
        case value
        when Wire then value.to_h
        when Array then value.map { |v| plain(v) }
        else value
        end
      end
    end

    Sort = Data.define(:column, :dir, :nulls) { include Wire }
    OffsetRange = Data.define(:start, :end) { include Wire }
    CursorRange = Data.define(:after, :before, :limit) { include Wire }
    Group = Data.define(:by, :keys) { include Wire }
    Pivot = Data.define(:by, :values) { include Wire }
    Tree = Data.define(:keys) { include Wire }
    # `and` and `or` nodes.
    Logic = Data.define(:op, :nodes) { include Wire }
    Not = Data.define(:op, :node) { include Wire }
    Leaf = Data.define(:column, :op, :value) { include Wire }

    Aggregate = Data.define(:column, :fn, :as) do
      include Wire

      # The output key: `as`, else `fn(column)`.
      def key
        as || "#{fn}(#{column})"
      end
    end

    # One entry of the server allow-list. The allow-list is the trust boundary.
    Column = Data.define(:name, :type, :key, :filter, :sort, :group, :aggregate, :search, :parent, :path) do
      # Makes the allow-list from hashes such as `{ name: "id", type: :number, key: true, sort: true }`.
      # `key:` names the key column. Bad configuration raises ArgumentError.
      def self.list(columns, key: nil)
        list = columns.map { |c| from(c.to_h.transform_keys(&:to_s), key) }
        keys = list.count(&:key)
        raise ArgumentError, "at most one key column" if keys > 1
        raise ArgumentError, "unknown key column #{key}" if key && keys.zero?

        check_tree(list)
        list.freeze
      end

      # The same rule as `createRowsHandler` in Node: one parent column of the key type, or one string
      # path column.
      def self.check_tree(list)
        tree = list.select(&:tree?)
        key_type = list.find(&:key)&.type
        return if tree.size <= 1 && tree.all? { |c| c.tree_type?(key_type) }

        raise ArgumentError, "tree data needs one parent column of the key type, or one string path column"
      end

      def tree?
        parent || path
      end

      # True when a parent column has the key type, and a path column is a string.
      def tree_type?(key_type)
        return type == key_type if parent

        !path || type == "string"
      end

      def self.from(hash, key)
        name = name(hash)
        new(name: name, type: pick(hash.fetch("type"), COLUMN_TYPES, "type"),
            key: hash["key"] == true || name == key.to_s,
            filter: picks(hash["filter"], FILTER_OPS, "filter op"),
            aggregate: picks(hash["aggregate"], AGGREGATE_FNS, "aggregate fn"),
            **%w[sort group search parent path].to_h { |flag| [flag.to_sym, hash[flag] == true] })
      end

      def self.name(hash)
        name = hash.fetch("name").to_s
        raise ArgumentError, "bad column name #{name.inspect}" unless IDENTIFIER.match?(name)
        raise ArgumentError, "reserved column name #{name.inspect}" if RESERVED_NAMES.include?(name)

        name.freeze
      end

      def self.pick(value, allowed, what)
        allowed.find { |a| a == value.to_s } || raise(ArgumentError, "unknown #{what} #{value.inspect}")
      end

      def self.picks(values, allowed, what)
        Array(values).map { |v| pick(v, allowed, what) }.freeze
      end
    end
  end
end
