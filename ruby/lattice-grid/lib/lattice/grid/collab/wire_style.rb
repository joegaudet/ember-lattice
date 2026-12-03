# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # The cell style and cell position rules of the wire parser.
      class Wire
        private

        def style(input, path)
          o = obj(input, path, [], STYLE_FLAGS + %w[color fill align valign border])
          out = flags(o, path).merge(choices(o, path))
          out["border"] = border(o["border"], "#{path}.border") if o.key?("border")
          out
        end

        # The text keys and the keys with a list of known values, in the TypeScript order.
        def choices(input, path)
          known = { "color" => nil, "fill" => nil, "align" => ALIGN, "valign" => VALIGN }
          known = known.select { |k, _| input.key?(k) }
          known.to_h { |k, list| [k, list ? one_of(input, k, list, path) : short(input[k], "#{path}.#{k}")] }
        end

        def flags(input, path)
          STYLE_FLAGS.select { |flag| input.key?(flag) }.to_h do |flag|
            fail!("#{path}.#{flag} must be a boolean") unless [true, false].include?(input[flag])

            [flag, input[flag]]
          end
        end

        def one_of(input, key, known, path)
          fail!("#{path}.#{key} is not known") unless known.include?(input[key])
          input[key]
        end

        def border(input, path)
          obj(input, path, [], SIDES).to_h { |side, v| [side, short(v, "#{path}.#{side}")] }
        end

        def cell(input, path)
          o = obj(input, path, %w[sheet row col])
          { "sheet" => id(o["sheet"], "#{path}.sheet"), "row" => id(o["row"], "#{path}.row"),
            "col" => id(o["col"], "#{path}.col") }
        end

        def corner(input, path)
          o = obj(input, path, %w[row col])
          { "row" => id(o["row"], "#{path}.row"), "col" => id(o["col"], "#{path}.col") }
        end

        def range(input, path)
          o = obj(input, path, %w[sheet start end])
          { "sheet" => id(o["sheet"], "#{path}.sheet"), "start" => corner(o["start"], "#{path}.start"),
            "end" => corner(o["end"], "#{path}.end") }
        end
      end
    end
  end
end
