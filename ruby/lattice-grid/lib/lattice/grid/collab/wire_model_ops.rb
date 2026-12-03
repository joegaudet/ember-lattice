# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # The rules of the model ops of the wire parser: notes and frozen panes. The engine does not
      # get these ops.
      class Wire
        private

        def set_note(input, path)
          o = obj(input, path, %w[type sheet row col note])
          note = nullable(o["note"]) { |x| text(x, "#{path}.note", LIMITS[:maxText]) }
          { "type" => "setNote" }.merge(cell(o.slice("sheet", "row", "col"), path), "note" => note)
        end

        def freeze_op(input, path)
          o = obj(input, path, %w[type sheet rows cols])
          { "type" => "freeze", "sheet" => id(o["sheet"], "#{path}.sheet"),
            "rows" => count(o["rows"], "#{path}.rows"), "cols" => count(o["cols"], "#{path}.cols") }
        end

        # An integer from 0 to maxIds. A whole Float is an integer, as in JSON.
        def count(input, path)
          ok = input.is_a?(Numeric) && !input.is_a?(Complex) && input.finite? && input == input.to_i
          return input.to_i if ok && input.between?(0, LIMITS[:maxIds])

          fail!("#{path} must be an integer from 0 to #{LIMITS[:maxIds]}")
        end
      end
    end
  end
end
