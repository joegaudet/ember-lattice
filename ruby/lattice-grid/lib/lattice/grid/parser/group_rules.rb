# frozen_string_literal: true

module Lattice
  module Grid
    # The rules for groups, aggregates and the pivot.
    class Parser
      private

      def group(input)
        hash = obj(input, "group", %w[by keys])
        return NONE if none?(hash)

        by = group_columns(get(hash, "by"), "group.by")
        keys = list(get(hash, "keys"), "group.keys", LIMITS[:maxGroupBy])
        return NONE if none?(by, keys)
        return err("group.keys", "too_many_keys", "keys.length must be at most by.length") if keys.size > by.size

        group_keys(by, keys)
      end

      def group_keys(by, keys)
        out = keys.each_with_index.map do |k, i|
          scalar(k, @columns.fetch(by[i]).type, "group.keys[#{i}]", nullable: true)
        end
        none?(*out) ? NONE : Group.new(by: by, keys: out.freeze)
      end

      def group_columns(input, path)
        items = list(input, path, LIMITS[:maxGroupBy])
        return NONE if none?(items)

        out = items.each_with_index.filter_map { |item, i| group_column(item, "#{path}[#{i}]") }
        out.size == items.size ? out.freeze : NONE
      end

      def group_column(item, path)
        col = column(item, path)
        return if none?(col)
        return col.name if col.group

        err(path, "not_groupable", %(cannot group by "#{col.name}")) && nil
      end

      def aggregates(input, path, taken)
        items = list(input, path, LIMITS[:maxList])
        return NONE if none?(items)

        used = Set.new([*taken, GROUP_COUNT_KEY])
        out = items.each_with_index.filter_map { |item, i| aggregate(item, "#{path}[#{i}]", used) }
        out.size == items.size ? out.freeze : NONE
      end

      def aggregate(item, path, used)
        hash = obj(item, path, %w[column fn as])
        return if none?(hash)

        col = column(get(hash, "column"), "#{path}.column")
        fn = pick(get(hash, "fn"), AGGREGATE_FNS)
        return err("#{path}.fn", "invalid", "unknown aggregate fn") && nil unless fn
        return if none?(col) || !aggregate_allowed?(col, fn, path)

        agg = output_name(hash, Aggregate.new(column: col.name, fn: fn, as: nil), path)
        unique(agg, path, used) if agg
      end

      def aggregate_allowed?(col, function, path)
        return true if col.aggregate.include?(function) && Grid.aggregate_fits_type?(function, col.type)

        err("#{path}.fn", "aggregate_not_allowed", %("#{function}" is not allowed on "#{col.name}"))
        false
      end

      # The aggregate with its `as`, or nil when `as` is bad.
      def output_name(hash, agg, path)
        return agg unless hash.key?("as")

        as = hash["as"]
        return nul("#{path}.as") && nil if Kind.string?(as) && Kind.bad_string?(as)
        return agg.with(as: String.new(as).freeze) if identifier?(as)

        err("#{path}.as", "invalid", "must be an identifier of at most 64 characters") && nil
      end

      def identifier?(value)
        Kind.string?(value) && value.size <= 64 && IDENTIFIER.match?(value) && !RESERVED_NAMES.include?(value)
      end

      def unique(agg, path, used)
        return err("#{path}.as", "invalid", %(duplicate output key "#{agg.key}")) && nil if used.include?(agg.key)

        used << agg.key
        agg
      end

      def pivot(input)
        hash = obj(input, "pivot", %w[by values])
        return NONE if none?(hash)

        by = group_columns(get(hash, "by"), "pivot.by")
        values = aggregates(get(hash, "values"), "pivot.values", [])
        none?(by, values) ? NONE : Pivot.new(by: by, values: values)
      end
    end
  end
end
