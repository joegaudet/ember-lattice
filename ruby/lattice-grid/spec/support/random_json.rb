# frozen_string_literal: true

# Random JSON-like values, with Ruby objects that JSON cannot make.
module RandomJson
  LEAVES = [
    nil, true, false, 0, -1, 1.5, Float::NAN, Float::INFINITY, 2**64, "", "x", "__proto__", "constructor",
    "\xFF".dup.force_encoding("UTF-8"), :sym, Object.new, "eq", "and", "not", "name", "salary", "2020-01-01"
  ].freeze
  KEYS = %w[op column value node nodes v range sort filter group by keys start end limit __proto__].freeze

  module_function

  def value(random, depth = 0)
    case depth > 4 ? 0 : random.rand(3)
    when 0 then LEAVES.sample(random: random)
    when 1 then Array.new(random.rand(4)) { value(random, depth + 1) }
    else Array.new(random.rand(4)) { [KEYS.sample(random: random), value(random, depth + 1)] }.to_h
    end
  end
end
