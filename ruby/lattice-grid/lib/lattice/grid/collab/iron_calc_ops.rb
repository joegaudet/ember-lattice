# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # The cell, row and column op handlers of `IronCalc`: `#apply` in engine.ts. Each handler
      # adds the module ops to `@batch` and moves the engine's own row and column IDs, so that each
      # op finds its cells at the positions that the ops before it in the batch made.
      class IronCalc
        HANDLERS = {
          "setCell" => :op_set_cell, "insertRows" => :op_insert, "insertCols" => :op_insert,
          "deleteRows" => :op_delete, "deleteCols" => :op_delete, "setName" => :op_set_name,
          "addSheet" => :op_add_sheet, "removeSheet" => :op_remove_sheet, "renameSheet" => :op_rename_sheet
        }.freeze

        private

        # Formats, styles and merges are Lattice state. They do not change a computed value.
        def add_op(operation)
          handler = HANDLERS[operation["type"]]
          send(handler, operation) if handler
        end

        def op_set_cell(operation) = set_cell(operation.values_at("sheet", "row", "col"), operation)

        def op_insert(operation)
          sheet = sheet_of(operation["sheet"])
          ids = sheet[axis_of(operation)]
          at = operation["before"] ? ids.index(operation["before"]) : ids.length
          raise EngineError, "no row or column #{operation['before']}" unless at

          axis_op(operation, sheet, at, operation["ids"].length)
          ids.insert(at, *operation["ids"])
          @ctx = nil
        end

        def op_delete(operation)
          axis = axis_of(operation)
          sheet = sheet_of(operation["sheet"])
          gone = operation["ids"].to_set
          shrunk = shrink(sheet["id"], axis, gone)
          delete_ids(operation, sheet, axis, gone)
          shrunk.each { |key, formula| set_cell(key, { "formula" => formula }) }
        end

        def delete_ids(operation, sheet, axis, gone)
          positions = sheet[axis].each_with_index.filter_map { |id, i| i if gone.include?(id) }
          runs(positions).each { |start, count| axis_op(operation, sheet, start, count) }
          sheet[axis] = sheet[axis].reject { |id| gone.include?(id) }
          forget_ids(sheet["id"], axis == "rows" ? 1 : 2, gone)
        end

        def forget_ids(sheet_id, on_axis, gone) = forget { |key| key[0] == sheet_id && gone.include?(key[on_axis]) }

        def axis_of(operation) = operation["type"].end_with?("Rows") ? "rows" : "cols"

        # `at` is 0-based here; the module takes 1-based rows and columns.
        def axis_op(operation, sheet, at, count)
          @batch << { "op" => operation["type"], "sheet" => @sheets.index(sheet), "at" => at + 1, "count" => count }
        end

        # Sets the value or the formula of `cell` (a doc cell or a setCell op) at `key`.
        def set_cell(key, cell)
          formula = cell["formula"]
          formula && Refs.range?(formula) ? @ranges[key] = formula : @ranges.delete(key)
          input = formula ? Refs.to_a1(formula, key[0], ctx) : input(cell["value"])
          sheet, row, col = position(key)
          @batch << { "op" => "set", "sheet" => sheet, "row" => row, "col" => col, "input" => input }
        end

        def position(key)
          row = ctx.dig(key[0], :rows, :index, key[1])
          col = ctx.dig(key[0], :cols, :index, key[2])
          raise EngineError, "no cell at #{key.inspect}" unless row && col

          [@sheets.index { |s| s["id"] == key[0] }, row + 1, col + 1]
        end

        # IronCalc 0.9.1 turns a range end that a delete removes into #REF!; Excel moves the end
        # inward. Gives the range formulas to set again after the delete (`#shrink` in engine.ts).
        def shrink(sheet_id, axis, gone)
          deletion = { "sheet" => sheet_id, axis => gone.to_a }
          @ranges.filter_map do |key, formula|
            next if skip_shrink?(key, formula, sheet_id, axis, gone)

            after = Refs.shrink_deleted(formula, key[0], ctx, deletion)
            [key, after] if after != formula || lost?(after, key[0], sheet_id, gone)
          end
        end

        # True when the delete removes the cell, or when its formula names no deleted ID (then the
        # formula does not change, and the scan is not necessary).
        def skip_shrink?(key, formula, sheet_id, axis, gone)
          (key[0] == sheet_id && gone.include?(axis == "rows" ? key[1] : key[2])) ||
            gone.none? { |id| formula.include?(id) }
        end

        def lost?(formula, sheet, deleted_sheet, gone)
          Refs.scan(formula).any? do |kind, _, ref|
            kind == :ref && (ref[:sheet] || sheet) == deleted_sheet &&
              [ref[:start], ref[:end]].compact.any? { |p| gone.include?(p[:row]) || gone.include?(p[:col]) }
          end
        end

        def forget(&gone)
          [@values, @ranges].each { |grid| grid.delete_if { |key, _| gone.call(key) } }
          @ctx = nil
        end

        # Groups positions into runs of `[start, count]`, from the last run to the first, so the
        # earlier positions stay correct while the module deletes.
        def runs(positions)
          positions.sort.reverse.slice_when { |a, b| a - 1 != b }.map { |run| [run.last, run.length] }
        end
      end
    end
  end
end
