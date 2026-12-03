# frozen_string_literal: true

module Lattice
  module Grid
    # The rules for the filter tree.
    class Parser
      private

      def filter(input, path, depth)
        return NONE if @stopped
        return NONE unless room?(path, depth)

        hash = rec(input)
        return err(path, "invalid", "must be an object") unless hash

        op = get(hash, "op")
        return logic(input, hash, path, depth) if pick(op, %w[and or])
        return negation(input, hash, path, depth) if pick(op, %w[not])

        leaf(input, hash, path)
      end

      # The depth check, then the node count, before the node is read.
      def room?(path, depth)
        if depth > LIMITS[:maxFilterDepth]
          stop(path, "too_deep", "filter depth is at most #{LIMITS[:maxFilterDepth]}")
          return false
        end
        @nodes += 1
        return true if @nodes <= LIMITS[:maxFilterNodes]

        stop("filter", "too_long", "at most #{LIMITS[:maxFilterNodes]} filter nodes")
        false
      end

      def stop(path, code, message)
        @stopped = true
        err(path, code, message)
      end

      def logic(input, hash, path, depth)
        obj(input, path, %w[op nodes])
        nodes = list(get(hash, "nodes"), "#{path}.nodes", LIMITS[:maxList], 1)
        return NONE if none?(nodes)

        out = children(nodes, path, depth)
        out.size == nodes.size ? Logic.new(op: pick(hash["op"], %w[and or]), nodes: out.freeze) : NONE
      end

      def children(nodes, path, depth)
        out = []
        nodes.each_with_index do |node, i|
          break if @stopped

          child = filter(node, "#{path}.nodes[#{i}]", depth + 1)
          out << child unless none?(child)
        end
        out
      end

      def negation(input, hash, path, depth)
        obj(input, path, %w[op node])
        node = filter(get(hash, "node"), "#{path}.node", depth + 1)
        none?(node) ? NONE : Not.new(op: "not", node: node)
      end

      def leaf(input, hash, path)
        op = pick(get(hash, "op"), FILTER_OPS)
        return unknown_op(input, path) unless op

        blank = %w[blank notBlank].include?(op)
        obj(input, path, blank ? %w[column op] : %w[column op value])
        col = leaf_column(get(hash, "column"), op, path)
        return NONE if none?(col)
        return Leaf.new(column: col.name, op: op, value: nil) if blank

        value = leaf_value(get(hash, "value"), op, col, "#{path}.value")
        none?(value) ? NONE : Leaf.new(column: col.name, op: op, value: value)
      end

      def unknown_op(input, path)
        obj(input, path, %w[column op value])
        err("#{path}.op", "invalid", "unknown op")
      end

      def leaf_column(input, operator, path)
        col = column(input, "#{path}.column")
        return col if none?(col) || (col.filter.include?(operator) && Grid.op_fits_type?(operator, col.type))

        err("#{path}.op", "op_not_allowed", %(op "#{operator}" is not allowed on "#{col.name}"))
      end

      def leaf_value(raw, operator, col, path)
        return scalar(raw, col.type, path) if SCALAR_OPS.include?(operator)

        items = value_list(raw, operator, path)
        return NONE if none?(items) || !values_room?(items, path)

        values = items.each_with_index.map { |v, i| scalar(v, col.type, "#{path}[#{i}]") }
        none?(*values) ? NONE : values.freeze
      end

      # `in` and `notIn` take 1 to maxList values; `between` and `inRange` take 2.
      def value_list(raw, operator, path)
        return list(raw, path, LIMITS[:maxList], 1) if %w[in notIn].include?(operator)

        list(raw, path, 2, 2)
      end

      def values_room?(items, path)
        @values += items.size
        return true if @values <= LIMITS[:maxFilterValues]

        stop(path, "too_long", "at most #{LIMITS[:maxFilterValues]} values in one filter")
        false
      end
    end
  end
end
