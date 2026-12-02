# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # The sheet and name op handlers of `IronCalc`, and the input text of a value.
      class IronCalc
        private

        def load_ops(doc)
          doc["sheets"].each_with_index { |sheet, i| add_sheet(sheet, i) }
          (doc["names"] || []).each { |name| op_set_name(name) }
          doc["sheets"].each { |sheet| load_cells(sheet) }
        end

        def load_cells(sheet) = sheet["cells"].each { |c| set_cell([sheet["id"], c["row"], c["col"]], c) }

        def op_set_name(operation) = @batch << name_op(operation["name"], operation["ref"])

        def op_add_sheet(operation) = add_sheet(operation, @sheets.length)

        def op_remove_sheet(operation)
          @batch << { "op" => "removeSheet", "sheet" => @sheets.index(sheet_of(operation["id"])) }
          @sheets.reject! { |s| s["id"] == operation["id"] }
          forget { |key| key[0] == operation["id"] }
        end

        def op_rename_sheet(operation)
          sheet = sheet_of(operation["id"])
          @batch << { "op" => "renameSheet", "sheet" => @sheets.index(sheet), "name" => operation["name"] }
          sheet["name"] = operation["name"]
          @ctx = nil
        end

        # `sheet` has the keys id, name, rows and cols. The module starts with one sheet, so the
        # first sheet of a doc is a rename.
        def add_sheet(sheet, index)
          op = index.zero? ? { "op" => "renameSheet", "sheet" => 0 } : { "op" => "addSheet" }
          @batch << op.merge("name" => sheet["name"])
          @sheets << sheet.slice("id", "name").merge("rows" => sheet["rows"].dup, "cols" => sheet["cols"].dup)
          @ctx = nil
        end

        def name_op(name, ref)
          formula = ref && Refs.to_a1(ref, @sheets.first&.fetch("id"), ctx)
          { "op" => "setName", "name" => name, "formula" => formula }
        end

        def sheet_of(id) = @sheets.find { |s| s["id"] == id } || raise(EngineError, "no sheet #{id}")

        def ctx = @ctx ||= Refs.context(@sheets)

        def input(value)
          case value
          when nil then ""
          when true then "TRUE"
          when false then "FALSE"
          when Numeric then number_input(value)
          when String then value.empty? ? "" : "'#{value}"
          else value["error"]
          end
        end

        # As JavaScript `String(n)`: no ".0" on a whole number.
        def number_input(value) = value == value.to_i && value.abs < 1e21 ? value.to_i.to_s : value.to_s
      end
    end
  end
end
