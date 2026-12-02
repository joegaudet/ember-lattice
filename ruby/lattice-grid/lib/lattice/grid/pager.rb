# frozen_string_literal: true

module Lattice
  module Grid
    # One page of output rows. `tuples` are the sort values of each row, for cursors. `known` is the row
    # count when the page knows it. `more` and `before` tell if rows come after and before the page.
    Page = Struct.new(:rows, :tuples, :cursor, :last, :known, :more, :before, keyword_init: true)

    # Offset or keyset paging over a level. The level gives `keys`, and `rows(cond, order, limit, offset)`
    # as [row, tuple] pairs. It fetches one more row than the page to find the next page.
    class Pager
      def initialize(context, level)
        @context = context
        @sql = context.sql
        @level = level
        @keys = level.keys
        @range = context.request.range
      end

      def page
        return offset_page if @range.is_a?(OffsetRange)

        at = cursor_tuple
        page = @range.before ? before_page(at) : after_page(at)
        page.cursor = cursor(page)
        page
      end

      private

      def cursor_tuple
        cursor = @range.after || @range.before
        path = @range.after ? "range.after" : "range.before"
        cursor && @context.cells.decode(cursor, @keys.map(&:first), path)
      end

      def cursor(page)
        out = {}
        return out if page.rows.empty?

        out[:next] = @context.cells.encode(page.tuples.last) if page.more
        out[:prev] = @context.cells.encode(page.tuples.first) if page.before
        out
      end

      def offset_page
        size = @range.end - @range.start
        got = @level.rows(nil, @keys, size + 1, @range.start)
        last = got.size <= size
        Page.new(rows: got.first(size).map(&:first), last: last, known: (offset_count(got) if last))
      end

      # On the last page the count is start + rows, unless the page is empty after the start.
      def offset_count(got)
        @range.start + got.size if got.any? || @range.start.zero?
      end

      def after_page(at)
        cond = at && ->(table) { Keyset.after(@sql, @keys, at, table) }
        got = @level.rows(cond, @keys, @range.limit + 1, 0)
        more = got.size > @range.limit
        pairs = got.first(@range.limit)
        known = pairs.size unless at || more
        page_of(pairs, more: more, before: before?(at, pairs), last: !more, known: known)
      end

      def before?(at, pairs)
        at && pairs.any? && @context.exists?(Keyset.before(@sql, @keys, pairs.first.last, @sql.table))
      end

      def before_page(at)
        cond = ->(table) { Keyset.before(@sql, @keys, at, table) }
        got = @level.rows(cond, Keyset.reverse(@keys), @range.limit + 1, 0)
        beyond = @context.exists?(Keyset.at_or_after(@sql, @keys, at, @sql.table))
        page_of(got.first(@range.limit).reverse, more: beyond, before: got.size > @range.limit, last: !beyond)
      end

      def page_of(pairs, **flags)
        Page.new(rows: pairs.map(&:first), tuples: pairs.map(&:last), **flags)
      end
    end

    # Paging over rows in memory, as the reference evaluator does: the one row of a pivot at the leaf
    # level. Its sort tuple is empty.
    class MemoryPager
      def initialize(context)
        @context = context
        @range = context.request.range
      end

      def page(rows)
        from, to = bounds(rows.size)
        Page.new(rows: rows[from...to], cursor: cursor(from, to, rows.size), last: to >= rows.size, known: rows.size)
      end

      private

      def bounds(size)
        return [@range.start, @range.end].map { |i| [i, size].min } if @range.is_a?(OffsetRange)

        cursor = @range.after || @range.before
        return [0, [@range.limit, size].min] unless cursor

        @context.cells.decode(cursor, [], @range.after ? "range.after" : "range.before")
        @range.after ? [size, size] : [0, 0]
      end

      def cursor(from, to, size)
        return if @range.is_a?(OffsetRange)

        out = {}
        out[:next] = @context.cells.encode([]) if to < size && to > from
        out[:prev] = @context.cells.encode([]) if from.positive? && to > from
        out
      end
    end
  end
end
