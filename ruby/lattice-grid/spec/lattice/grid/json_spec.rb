# frozen_string_literal: true

RSpec.describe Lattice::Grid::Json do
  describe ".generate" do
    # The expected text comes from String(x) in Node 24.
    {
      1e-7 => "1e-7", 1.0 => "1", 0.1 => "0.1", 1.5 => "1.5", -2.5 => "-2.5", 1e21 => "1e+21", 1.5e21 => "1.5e+21",
      123_456_789_012_345_680_000.0 => "123456789012345680000", 1e-6 => "0.000001", 0.000001234 => "0.000001234",
      -1e-7 => "-1e-7", 2.0**53 => "9007199254740992", 2.0**60 => "1152921504606847000", 5e-324 => "5e-324",
      1.7976931348623157e308 => "1.7976931348623157e+308", 100 => "100", 0.0 => "0", 12_345.678 => "12345.678"
    }.each do |number, text|
      it("writes #{number.inspect} as JavaScript does: #{text}") {
        expect(described_class.generate(number)).to eq(text)
      }
    end

    it "writes compact arrays" do
      expect(described_class.generate([1e-7, nil, true, "a\"b", 2])).to eq('[1e-7,null,true,"a\\"b",2]')
    end
  end

  describe ".parse" do
    # `slashes` backslashes, then the text `rest`, in one JSON string. Odd: the last backslash starts an escape.
    body = ->(slashes, rest) { %(["#{'\\' * slashes}#{rest}"]) }

    {
      "an escaped backslash, then the text uD800" => [body.call(2, "uD800"), ["\\uD800"]],
      "two escaped backslashes, then the text ud800" => [body.call(4, "ud800"), ["\\\\ud800"]],
      "an escaped backslash, then a lone escape" => [body.call(3, "uD800"), ["\\\u0000"]],
      "two escaped backslashes, then a lone escape" => [body.call(5, "uDBFF"), ["\\\\\u0000"]],
      "a valid pair in upper case" => [body.call(1, "uD83D\\uDE00"), ["\u{1F600}"]],
      "a lone low surrogate" => [body.call(1, "uDC00"), ["\u0000"]],
      "a high surrogate before an escaped backslash" => [body.call(1, "uD800\\\\uDC00"), ["\u0000\\uDC00"]]
    }.each do |name, (text, value)|
      it("reads #{name}") { expect(described_class.parse(text)).to eq(value) }
    end

    it "turns a lone surrogate escape into U+0000, and keeps pairs and escaped backslashes" do
      expect(described_class.parse('["a\\ud800", "\\udc00\\ud800x", "\\ud83d\\ude00", "\\\\ud800"]'))
        .to eq(["a\u0000", "\u0000\u0000x", "\u{1F600}", "\\ud800"])
    end
  end
end
