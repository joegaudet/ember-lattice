# frozen_string_literal: true

# The allow-list checks of `Column.list`. Tree data has the same rule as `createRowsHandler` in Node.
RSpec.describe Lattice::Grid::Column, ".list" do
  let(:id) { { name: "id", type: "number", key: true } }
  let(:message) { "tree data needs one parent column of the key type, or one string path column" }

  {
    "a parent column and a path column" => [{ name: "up", type: "number", parent: true },
                                            { name: "path", type: "string", path: true }],
    "a parent column not of the key type" => [{ name: "up", type: "string", parent: true }],
    "a path column that is not a string" => [{ name: "path", type: "number", path: true }]
  }.each do |name, tree|
    it "rejects #{name}" do
      expect { described_class.list([id, *tree]) }.to raise_error(ArgumentError, message)
    end
  end

  it "accepts one parent column of the key type" do
    expect(described_class.list([id, { name: "up", type: "number", parent: true }]).size).to eq(2)
  end
end
