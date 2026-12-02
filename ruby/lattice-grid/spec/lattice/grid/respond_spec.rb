# frozen_string_literal: true

require "json"

RSpec.describe Lattice::Grid, ".respond" do
  request = ParseFixtures.with("range", { "start" => 0, "end" => 2 })
  let(:small) { ParseFixtures.with("range", { "start" => 0, "end" => 2 }) }

  rails_params = Struct.new(:data) do
    def to_unsafe_h
      data
    end
  end

  def respond(params, **)
    described_class.respond(Database.models.first.all, params, columns: Conformance.dataset.fetch("columns"),
                                                               key: "id", **)
  end

  def codes(params, **)
    respond(params, **)[:errors]&.map { |e| e[:code] }
  end

  {
    "a Hash" => request, "a JSON body" => JSON.generate(request),
    "Rails params with routing keys" => rails_params.new(request.merge("controller" => "people", "action" => "rows"))
  }.each do |name, input|
    it("answers #{name}") { expect(respond(input)[:rows].map { |r| r["id"] }).to eq([1, 2]) }
  end

  ParseFixtures.strings("@").each do |place, part|
    ["a\\ud800b", "\\udc00", "\\ude00\\ud83d"].each do |bad|
      it "rejects the lone surrogate escape #{bad} in the #{place} with bad_string" do
        expect(codes(JSON.generate(part).gsub("@", bad))).to eq(["bad_string"])
      end
    end
  end

  {
    "a valid surrogate pair" => '"\\ud83d\\ude00"', "an escaped backslash" => '"\\\\ud800"',
    "an escaped backslash before uD800" => '"\\\\uD800"'
  }.each do |name, text|
    it "keeps #{name}" do
      expect(respond(JSON.generate(small.merge("search" => "x")).sub('"x"') { text })[:rows]).to eq([])
    end
  end

  it "reads an escaped backslash before uD800 as the 6-character text \\uD800" do
    body = JSON.generate(small.merge("search" => "x")).sub('"x"') { '"\\\\uD800"' }
    expect(Lattice::Grid::Json.parse(body)["search"]).to eq("\\uD800")
  end

  {
    "an escaped backslash, then a lone escape" => '"\\\\\\uD800"', "a lone low surrogate" => '"\\uDC00"'
  }.each do |name, text|
    it "rejects #{name} with bad_string" do
      expect(codes(JSON.generate(small.merge("search" => "x")).sub('"x"') { text })).to eq(["bad_string"])
    end
  end

  { "not JSON" => ["{nope", "invalid"], "too deep" => ["[" * 100_000, "too_deep"] }.each do |name, (body, code)|
    it("rejects a body that is #{name}") { expect(codes(body)).to eq([code]) }
  end

  it "rejects a body that is too big" do
    expect(codes(JSON.generate(small), max_body: 10)).to eq(["too_long"])
  end
end
