# frozen_string_literal: true

module Lattice
  module Grid
    # The rules for the request, the range and the sort.
    class Parser
      REQUEST_KEYS = %w[v range sort filter search group aggregate pivot columns count tree].freeze

      # The request, or NONE.
      def request(input)
        hash = obj(input, "", REQUEST_KEYS)
        return NONE if none?(hash)

        version(get(hash, "v"))
        parts = required_parts(hash)
        optional = optional_parts(hash)
        optional[:tree] = tree_part(hash, parts, optional)
        return NONE if none?(*parts.values)

        Request.new(v: 1, **parts, **optional)
      end

      private

      def version(value)
        err("v", "invalid", "must be 1") unless (Kind.of?(value, Integer) || Kind.of?(value, Float)) && value == 1
      end

      def required_parts(hash)
        range = range(get(hash, "range"))
        sort = sort(get(hash, "sort"))
        raw = get(hash, "filter")
        filter = raw.nil? ? nil : filter(raw, "filter", 1)
        group = group(get(hash, "group"))
        aggregate = aggregates(get(hash, "aggregate"), "aggregate", none?(group) ? [] : group.by)
        { range: range, sort: sort, filter: filter, group: group, aggregate: aggregate }
      end

      def optional_parts(hash)
        search = hash.key?("search") ? str(hash["search"], "search", LIMITS[:maxSearch]) : nil
        pivot = hash.key?("pivot") ? pivot(hash["pivot"]) : nil
        parts = { search: search, pivot: pivot, columns: projection(hash), count: count(hash) }
        parts.transform_values { |v| none?(v) ? nil : v }
      end

      def projection(hash)
        return unless hash.key?("columns")

        items = list(hash["columns"], "columns", LIMITS[:maxList])
        return NONE if none?(items)

        columns = items.each_with_index.map { |c, i| column(c, "columns[#{i}]") }
        columns.reject { |c| none?(c) }.map(&:name).freeze
      end

      def count(hash)
        return unless hash.key?("count")

        value = hash["count"]
        Kind.boolean?(value) ? value : err("count", "invalid", "must be a boolean")
      end

      def range(input)
        hash = rec(input)
        return offset_range(input, hash) if hash && (hash.key?("start") || hash.key?("end"))

        hash = obj(input, "range", %w[after before limit])
        return NONE if none?(hash)

        limit = Kind.safe_int(get(hash, "limit"))
        return cursor_range(hash, limit) if limit&.between?(1, LIMITS[:maxPage])

        err("range.limit", "bad_range", "needs an integer from 1 to #{LIMITS[:maxPage]}")
      end

      def offset_range(input, hash)
        obj(input, "range", %w[start end])
        start = Kind.safe_int(get(hash, "start"))
        stop = Kind.safe_int(get(hash, "end"))
        unless start && stop && start >= 0 && stop >= start
          return err("range", "bad_range", "needs integers with 0 <= start <= end")
        end
        return err("range", "bad_range", "at most #{LIMITS[:maxPage]} rows") if stop - start > LIMITS[:maxPage]

        OffsetRange.new(start: start, end: stop)
      end

      def cursor_range(hash, limit)
        return err("range", "bad_range", "use after or before, not both") if hash.key?("after") && hash.key?("before")
        return err("range", "bad_range", "cursor paging needs a key column") unless @key

        cursors = %w[after before].select { |k| hash.key?(k) }.to_h do |k|
          [k.to_sym, str(hash[k], "range.#{k}", LIMITS[:maxCursor])]
        end
        return NONE if none?(*cursors.values)

        CursorRange.new(after: nil, before: nil, limit: limit, **cursors)
      end

      def sort(input)
        items = list(input, "sort", LIMITS[:maxSort])
        return NONE if none?(items)

        items.each_with_index.filter_map { |item, i| sort_item(item, "sort[#{i}]") }.freeze
      end

      def sort_item(item, path)
        hash = obj(item, path, %w[column dir nulls])
        return if none?(hash)

        col = sort_column(get(hash, "column"), "#{path}.column")
        dir = pick(get(hash, "dir"), %w[asc desc])
        err("#{path}.dir", "invalid", 'must be "asc" or "desc"') unless dir
        nulls = sort_nulls(hash, path)
        Sort.new(column: col.name, dir: dir, nulls: nulls) unless none?(col) || dir.nil?
      end

      def sort_column(input, path)
        col = column(input, path)
        err(path, "not_sortable", %(cannot sort by "#{col.name}")) unless none?(col) || col.sort
        col
      end

      def sort_nulls(hash, path)
        nulls = pick(get(hash, "nulls"), %w[first last])
        err("#{path}.nulls", "invalid", 'must be "first" or "last"') if hash.key?("nulls") && !nulls
        nulls
      end
    end
  end
end
