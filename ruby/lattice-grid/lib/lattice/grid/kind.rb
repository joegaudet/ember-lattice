# frozen_string_literal: true

module Lattice
  module Grid
    # Type checks that never raise. `case value when klass` calls `klass === value`, which works also on
    # a BasicObject, where `value.is_a?` does not exist.
    module Kind
      MAX_SAFE = (2**53) - 1

      module_function

      def of?(value, klass)
        case value
        when klass then true
        else false
        end
      end

      def string?(value)
        of?(value, String)
      end

      def boolean?(value)
        true.equal?(value) || false.equal?(value)
      end

      # U+0000, or a lone surrogate. In Ruby a lone surrogate is invalid UTF-8.
      def bad_string?(value)
        return true unless value.valid_encoding?
        return true unless value.encoding == Encoding::UTF_8 || value.ascii_only?

        value.include?("\u0000")
      end

      # The length in UTF-16 code units, as in JavaScript.
      def js_length(value)
        return value.size if value.ascii_only?
        return value.bytesize unless value.valid_encoding?

        value.encode("UTF-16LE").bytesize / 2
      end

      # A JSON number, or nil. An integer that JavaScript cannot hold exactly becomes a Float.
      def number(value)
        case value
        when Integer then value.abs > MAX_SAFE ? value.to_f : value
        when Float then value if value.finite?
        end
      end

      # Number.isSafeInteger: an Integer, or a whole Float, within 2**53 - 1.
      def safe_int(value)
        value = value.to_i if of?(value, Float) && value.finite? && value == value.floor
        value if of?(value, Integer) && value.abs <= MAX_SAFE
      end
    end
  end
end
