# frozen_string_literal: true

# A port of packages/server/tests/collab/wire.test.ts. The Node fixture also checks the error
# messages against the TypeScript parser.
RSpec.describe Lattice::Grid::Collab::Wire, ".parse" do
  include CollabHelpers

  def parse(input) = described_class.parse(input)
  def submit(ops, extra = {}) = submit_message("a", "a-1", 0, ops).merge(extra)

  let(:set_cell) { set("r1", "c1", 2) }
  let(:range) { area("r1", "c1", "r2", "c2") }
  let(:limits) { Lattice::Grid::Collab::LIMITS }
  let(:all_ops) do
    [formula("r1", "c1", "=SUM({{c1,r2:c1,r3}})"), set("r1", "c1", { "error" => "#DIV/0!" }),
     set("r1", "c1", 1).except("value"),
     { "type" => "deleteRows", "sheet" => "s1", "ids" => ["r1"] },
     { "type" => "insertCols", "sheet" => "s1", "ids" => ["k1"], "before" => "c1" },
     { "type" => "deleteCols", "sheet" => "s1", "ids" => ["c2"] },
     { "type" => "setFormat", "range" => range, "format" => "0.00" },
     { "type" => "setStyle", "range" => range,
       "style" => { "bold" => true, "border" => { "top" => "1px solid #000" } } },
     { "type" => "merge", "range" => range }, { "type" => "unmerge", "range" => range },
     { "type" => "setName", "name" => "Total", "ref" => "{{s1!c1,r1}}" },
     { "type" => "addSheet", "id" => "s2", "name" => "Data", "rows" => ["q1"], "cols" => ["k1"] },
     { "type" => "renameSheet", "id" => "s2", "name" => "Data 2" }, { "type" => "removeSheet", "id" => "s2" }]
  end

  it "accepts a join and gives a fresh copy" do
    join = join_message("a", nil).merge("name" => "Ann")
    result = parse(join)
    expect([result.ok?, result.message, result.message.equal?(join)]).to eq([true, join, false])
  end

  it "accepts a submit and a presence message" do
    presence = presence_message({ "sheet" => "s1", "row" => "r1", "col" => "c1" }, range)
    input = submit([set_cell, { "type" => "insertRows", "sheet" => "s1", "ids" => ["n1"], "before" => nil }])
    expect([parse(input).message, parse(presence).message]).to eq([input, presence])
  end

  it "accepts each op type" do
    expect(parse(submit(all_ops)).message).to eq(submit(all_ops))
  end

  it "reads a whole float as an integer, as JSON numbers do" do
    expect(parse(submit([set_cell], "baseSeq" => 3.0)).message["baseSeq"]).to be(3)
  end

  {
    "not an object" => -> { "hello" },
    "an unknown version" => -> { submit([set_cell]).merge("v" => 2) },
    "an unknown type" => -> { { "v" => 1, "type" => "hack", "docId" => "d1" } },
    "an unknown key" => -> { submit([set_cell]).merge("admin" => true) },
    "an unknown op key" => -> { submit([set_cell.merge("extra" => 1)]) },
    "an unknown op type" => -> { submit([{ "type" => "dropTable", "sheet" => "s1" }]) },
    "a bad ID" => -> { submit([set_cell.merge("row" => "r 1")]) },
    "an ID with a newline" => -> { submit([set_cell.merge("row" => "r1\nr2")]) },
    "a prototype key" => -> { join_message("a", nil).merge("__proto__" => {}) },
    "a value that is not finite" => -> { submit([set_cell.merge("value" => Float::INFINITY)]) },
    "an unknown error value" => -> { submit([set_cell.merge("value" => { "error" => "=HACK()" })]) },
    "a formula without =" => -> { submit([formula("r1", "c1", "SUM(1)")]) },
    "a lone surrogate" => -> { submit([set_cell.merge("value" => "a\xED\xA0\x80")]) },
    "a U+0000" => -> { submit([set_cell.merge("value" => "a\u0000")]) },
    "a bad sheet name" => -> { submit([{ "type" => "renameSheet", "id" => "s1", "name" => "a/b" }]) },
    "a negative baseSeq" => -> { submit([set_cell], "baseSeq" => -1) },
    "a fractional baseSeq" => -> { submit([set_cell], "baseSeq" => 1.5) },
    "too many ops" => -> { submit(Array.new(limits[:maxOps] + 1) { set_cell }) },
    "too long a string" => -> { submit([set_cell.merge("value" => "x" * (limits[:maxText] + 1))]) },
    "too long a string in UTF-16 units" => lambda {
      submit([set_cell.merge("value" => "\u{1F600}" * ((limits[:maxText] / 2) + 1))])
    },
    "too many IDs" => lambda {
      submit([{ "type" => "deleteRows", "sheet" => "s1", "ids" => Array.new(limits[:maxIds] + 1) do |i|
        "r#{i}"
      end }])
    },
    "a deep style" => lambda {
      submit([{ "type" => "setStyle", "range" => {}, "style" => { "border" => { "top" => {} } } }])
    },
    "a Symbol key" => -> { { v: 1, type: "join" } }
  }.each do |name, input|
    it "rejects #{name} and never raises" do
      result = parse(instance_exec(&input))
      expect([result.ok?, result.error]).to match([false, /\S/])
    end
  end

  it "gives the messages of the TypeScript parser" do
    expect(parse(submit([set_cell.merge("row" => "r 1")])).error).to eq("ops[0].row must match /^[\\w.-]+$/")
  end

  it "gives a generic error when the input raises" do
    input = submit([set_cell])
    allow(input).to receive(:each_key).and_raise(ArgumentError)
    expect(parse(input).error).to eq("the message is not valid")
  end

  it "gives the results of the TypeScript parser for each case of the Node fixture" do
    got = CollabFixture.data["parse"].map do |c|
      r = parse(c["input"])
      r.ok? ? { "ok" => true, "message" => r.message } : { "ok" => false, "error" => r.error }
    end
    expect(got).to eq(CollabFixture.data["parse"].map { |c| c["output"] })
  end
end
