# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # The formula engine of the server: IronCalc in the WASI module (ADR 0007, ADR 0020). A port
      # of packages/formula-ironcalc/src/engine.ts. The workbook stays loaded: `apply` turns the
      # ops of one submit into one `ic_apply_batch` call, and the module gives the cells that
      # changed. The op handlers are in iron_calc_ops.rb and iron_calc_sheets.rb.
      class IronCalc
        def initialize
          @values = {}
        end

        # Loads a sheet doc: `{ "sheets" => [{ id, name, rows, cols, cells }], "names" => [...] }`.
        def load(doc)
          @book ? @book.reset : @book = WasmBook.new
          @sheets = []
          @ranges = {}
          @values = {}
          @ctx = nil
          @batch = []
          load_ops(doc)
          run
          nil
        end

        # The current value of each cell with content, as changes.
        def values = @values.map { |key, value| change(*key, value) }

        # Applies the ops of one submit in place and gives the computed values that changed.
        # After an EngineError, call `load` again: the ops before the bad op stay applied.
        def apply(ops)
          @batch = []
          ops.each { |operation| add_op(operation) }
          run
        end

        private

        def run
          JSON.parse(@book.apply_batch(JSON.generate(@batch))).filter_map do |sheet, row, col, typed|
            key = key_of(sheet, row, col)
            value = read(typed)
            changed = changed?(key, value)
            value.nil? ? @values.delete(key) : @values[key] = value
            change(*key, value) if changed
          end
        end

        def key_of(sheet, row, col)
          s = @sheets[sheet]
          [s["id"], s["rows"][row - 1], s["cols"][col - 1]]
        end

        def change(sheet, row, col, value) = { "sheet" => sheet, "row" => row, "col" => col, "value" => value }

        def changed?(key, value)
          return !value.nil? unless @values.key?(key)

          prev = @values[key]
          prev.is_a?(Hash) && value.is_a?(Hash) ? prev["error"] != value["error"] : prev != value
        end

        def read(typed)
          case typed[0, 2]
          when "n:" then number([typed[2..].to_i(16)].pack("Q>").unpack1("G"))
          when "b:" then typed == "b:true"
          when "s:" then typed[2..]
          when "e:" then { "error" => typed[2..] }
          end
        end

        # 15 significant digits, as the TypeScript engine reads them through a number format.
        def number(raw)
          return raw unless raw.finite?

          n = Float(format("%.14e", raw))
          n == n.round && n.abs < 1e15 ? n.round : n
        end
      end
    end
  end
end
