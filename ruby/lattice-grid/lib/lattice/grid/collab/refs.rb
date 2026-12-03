# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # A port of the parts of packages/formula/src/refs.ts, a1.ts and scan.ts that the server
      # uses. A stored formula names rows and columns by ID: `{{c1,r1}}`, `{{s2!c1,r1:c3,r9}}`.
      module Refs
        ID = "[A-Za-z0-9_.-]"
        PART = "(\\$?)(#{ID}*),(\\$?)(#{ID}*)".freeze
        STORED = /\G\{\{(?:(#{ID}+)!)?#{PART}(?::#{PART})?\}\}/
        WORD = /[A-Za-z0-9_.$]/
        REF_ERROR = "#REF!"

        # The axes of the sheets: `{ id => { name:, rows: {ids:, index:}, cols: {ids:, index:} } }`.
        def self.context(sheets)
          axis = ->(ids) { { ids: ids, index: ids.each_with_index.to_h } }
          sheets.to_h { |s| [s["id"], { name: s["name"], rows: axis.call(s["rows"]), cols: axis.call(s["cols"]) }] }
        end

        # Splits a stored formula into text and ref tokens that join back to the input. A ref is
        # found only at a token start and never in a string literal.
        def self.scan(formula)
          tokens = []
          pos = 0
          while pos < formula.length
            tokens << token_at(formula, pos)
            pos += tokens.last[1].length
          end
          join_text(tokens)
        end

        def self.join_text(tokens)
          tokens.chunk_while { |a, b| a[0] == :text && b[0] == :text }
                .map { |run| run[0][0] == :ref ? run[0] : [:text, run.sum("") { |t| t[1] }] }
        end

        def self.token_at(formula, pos)
          match = ref_at(formula, pos)
          return [:ref, match[0], read(match)] if match

          [:text, formula[pos...(formula[pos] == '"' ? string_end(formula, pos) : word_end(formula, pos))]]
        end

        def self.string_end(formula, pos)
          j = pos + 1
          j += formula[j] == '"' ? 2 : 1 while j < formula.length && !(formula[j] == '"' && formula[j + 1] != '"')
          j + 1
        end

        # Skips the rest of a name, so that `ABCD1` or `Tax2` is never read in part.
        def self.word_end(formula, pos)
          j = pos + 1
          j += 1 while WORD.match?(formula[pos]) && j < formula.length && WORD.match?(formula[j])
          j
        end

        def self.ref_at(formula, pos)
          prev = pos.zero? ? "" : formula[pos - 1]
          return if WORD.match?(prev) || ["'", "]", "}"].include?(prev)

          STORED.match(formula, pos)
        end

        def self.read(match)
          part = lambda { |k|
            { col_abs: match[k] == "$", col: presence(match[k + 1]), row_abs: match[k + 2] == "$",
              row: presence(match[k + 3]) }
          }
          { sheet: match[1], start: part.call(2), end: match[6] && part.call(6) }
        end

        def self.presence(text) = text.nil? || text.empty? ? nil : text

        def self.print_stored(ref)
          part = ->(p) { "#{'$' if p[:col_abs] && p[:col]}#{p[:col]},#{'$' if p[:row_abs] && p[:row]}#{p[:row]}" }
          "{{#{"#{ref[:sheet]}!" if ref[:sheet]}#{part.call(ref[:start])}#{":#{part.call(ref[:end])}" if ref[:end]}}}"
        end

        def self.range?(formula)
          scan(formula).any? { |kind, _, ref| kind == :ref && ref[:end] }
        end

        # Converts a stored formula on sheet `sheet_id` to A1 text. A lost ref prints as `#REF!`.
        def self.to_a1(formula, sheet_id, ctx)
          scan(formula).map do |kind, text, ref|
            next text if kind == :text

            resolve(ref, sheet_id, ctx) || REF_ERROR
          end.join
        end

        def self.resolve(ref, sheet_id, ctx)
          sheet = ctx[ref[:sheet] || sheet_id] or return
          parts = [ref[:start], ref[:end]].compact.map { |part| a1_part(part, sheet) }
          return if parts.include?(nil)

          "#{"#{quote_sheet(sheet[:name])}!" if ref[:sheet]}#{parts.join(':')}"
        end

        # One end of a ref in A1 form, or nil when its row or column is gone.
        def self.a1_part(part, sheet)
          row = index_of(sheet[:rows], part[:row])
          col = index_of(sheet[:cols], part[:col])
          return if row == :lost || col == :lost

          "#{label(part[:col_abs], col && column_label(col))}#{label(part[:row_abs], row && (row + 1))}"
        end

        def self.index_of(axis, id) = id.nil? ? nil : axis[:index].fetch(id, :lost)

        def self.label(abs, text) = text.nil? ? "" : "#{'$' if abs}#{text}"

        def self.column_label(index)
          label = +""
          n = index + 1
          while n.positive?
            label.prepend((65 + ((n - 1) % 26)).chr)
            n = (n - 1) / 26
          end
          label
        end

        def self.quote_sheet(name)
          plain = /\A[A-Za-z_][A-Za-z0-9_.]*\z/.match?(name) && !/\A[A-Za-z]{1,3}\d+\z|\AR\d*C\d*\z/i.match?(name)
          plain ? name : "'#{name.gsub("'", "''")}'"
        end
      end
    end
  end
end
