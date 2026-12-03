# frozen_string_literal: true

require "json"

module Lattice
  module Grid
    # JSON that agrees with JavaScript.
    module Json
      # One escape: a surrogate pair, a lone surrogate, or any other escape.
      ESCAPE = /\\(?:u[dD][89abAB]\h{2}\\u[dD][c-fC-F]\h{2}|(u[dD][89a-fA-F]\h{2})|.)/m
      NUMBER = /\A(\d+)\.(\d+)(?:e([+-]\d+))?\z/

      module_function

      # JSON.parse raises on a lone surrogate escape such as `\ud800`, which JavaScript accepts.
      # The escape becomes U+0000, so the parser rejects the string with `bad_string`, as for NUL.
      def parse(text, **)
        JSON.parse(text.gsub(ESCAPE) { Regexp.last_match(1) ? "\\u0000" : Regexp.last_match(0) }, **)
      end

      # Compact JSON with numbers as JavaScript writes them (`1e-7`, `1` for 1.0).
      # A pivot field is this JSON, so it must be the same in every server.
      def generate(value)
        case value
        when Array then "[#{value.map { |v| generate(v) }.join(',')}]"
        when Float then number(value)
        else JSON.generate(value)
        end
      end

      def number(float)
        return "0" if float.zero?
        return "-#{number(-float)}" if float.negative?

        format_digits(*digits(float))
      end

      # The significant digits of a positive Float, and the place of the decimal point after the first digit.
      def digits(float)
        whole, fraction, exponent = NUMBER.match(float.to_s).captures
        all = whole + fraction
        lead = all[/\A0*/].size
        [all[lead..].sub(/0+\z/, ""), whole.size + exponent.to_i - lead]
      end

      # The steps of Number::toString in ECMA-262: the value is 0.digits times 10 to the power of `point`.
      def format_digits(digits, point)
        return digits + ("0" * (point - digits.size)) if point.between?(digits.size, 21)
        return "#{digits[0, point]}.#{digits[point..]}" if point.between?(1, 21)
        return "0.#{'0' * -point}#{digits}" if point.between?(-5, 0)

        exponent(digits, point - 1)
      end

      def exponent(digits, power)
        "#{digits[0]}#{".#{digits[1..]}" if digits.size > 1}e#{power.negative? ? '-' : '+'}#{power.abs}"
      end
    end
  end
end
