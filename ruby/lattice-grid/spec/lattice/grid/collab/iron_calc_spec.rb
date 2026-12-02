# frozen_string_literal: true

require "lattice/grid/collab"

# The IronCalc WASI engine in wasmtime. It keeps the workbook and applies each batch in place.
RSpec.describe Lattice::Grid::Collab::IronCalc do
  def sheet_doc(cells, names = [])
    { "sheets" => [{ "id" => "s1", "name" => "Sheet1", "rows" => %w[r1 r2 r3], "cols" => %w[c1 c2], "cells" => cells }],
      "names" => names }
  end

  def cell(row, col, key, value) = { "row" => row, "col" => col, key => value }

  let(:engine) { described_class.new }
  let(:base) do
    [cell("r1", "c1", "value", 2), cell("r2", "c1", "value", 3), cell("r3", "c1", "formula", "=SUM({{c1,r1:c1,r2}})")]
  end

  let(:mixed) do
    [cell("r1", "c1", "formula", "=0.1+0.2"), cell("r1", "c2", "formula", "=1/0"), cell("r2", "c1", "value", true),
     cell("r2", "c2", "value", "12"), cell("r3", "c1", "value", { "error" => "#N/A" })]
  end

  it "gives the values of the cells with content after a load" do
    engine.load(sheet_doc(base))
    expect(engine.values.map { |c| c["value"] }).to eq([2, 3, 5])
  end

  it "gives only the values that change after an apply" do
    engine.load(sheet_doc(base))
    op = { "type" => "setCell", "sheet" => "s1", "row" => "r1", "col" => "c1", "value" => 10 }
    expect(engine.apply([op])).to eq([{ "sheet" => "s1", "row" => "r1", "col" => "c1", "value" => 10 },
                                      { "sheet" => "s1", "row" => "r3", "col" => "c1", "value" => 13 }])
  end

  it "reads numbers with 15 digits, errors, booleans and text" do
    engine.load(sheet_doc(mixed))
    values = engine.values.map { |c| c["value"] }
    expect(values).to eq([0.3, { "error" => "#DIV/0!" }, true, "12", { "error" => "#N/A" }])
  end

  it "gives a null change for a cell that an op cleared" do
    engine.load(sheet_doc(base))
    op = { "type" => "setCell", "sheet" => "s1", "row" => "r2", "col" => "c1" }
    expect(engine.apply([op]).map { |c| c["value"] }).to eq([nil, 2])
  end

  it "reads the text of an error code as text, not as an error" do
    engine.load(sheet_doc([cell("r1", "c1", "formula", '="#N/A"'), cell("r2", "c1", "formula", "=NA()")]))
    expect(engine.values.map { |c| c["value"] }).to eq(["#N/A", { "error" => "#N/A" }])
  end

  it "moves the cells and the ranges on an insert" do
    engine.load(sheet_doc(base))
    ops = [{ "type" => "insertRows", "sheet" => "s1", "ids" => ["rx"], "before" => "r2" },
           { "type" => "setCell", "sheet" => "s1", "row" => "rx", "col" => "c1", "value" => 10 }]
    expect(engine.apply(ops)).to eq([{ "sheet" => "s1", "row" => "rx", "col" => "c1", "value" => 10 },
                                     { "sheet" => "s1", "row" => "r3", "col" => "c1", "value" => 15 }])
  end

  it "moves a range end that a delete removes inward, as Excel does" do
    engine.load(sheet_doc(base))
    expect(engine.apply([{ "type" => "deleteRows", "sheet" => "s1", "ids" => ["r2"] }]))
      .to eq([{ "sheet" => "s1", "row" => "r3", "col" => "c1", "value" => 2 }])
  end

  it "gives #REF! for a range that a delete removes in full, as a fresh load does" do
    engine.load(sheet_doc(base))
    expect(engine.apply([{ "type" => "deleteRows", "sheet" => "s1", "ids" => %w[r1 r2] }]))
      .to eq([{ "sheet" => "s1", "row" => "r3", "col" => "c1", "value" => { "error" => "#REF!" } }])
  end

  it "uses the real sheet names, also after a rename" do
    engine.load(sheet_doc(base))
    ops = [{ "type" => "renameSheet", "id" => "s1", "name" => "Totals" },
           { "type" => "setCell", "sheet" => "s1", "row" => "r2", "col" => "c2",
             "formula" => '=INDIRECT("Totals!A1")' }]
    expect(engine.apply(ops)).to eq([{ "sheet" => "s1", "row" => "r2", "col" => "c2", "value" => 2 }])
  end

  it "raises an EngineError on a name that IronCalc refuses" do
    expect { engine.load(sheet_doc(base, [{ "name" => "Bad", "ref" => "((((" }])) }
      .to raise_error(Lattice::Grid::Collab::EngineError)
  end
end
