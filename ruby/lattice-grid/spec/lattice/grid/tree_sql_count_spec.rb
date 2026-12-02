# frozen_string_literal: true

# The child count of the path shape uses SQL that MySQL also runs: CONCAT, and a cast to CHAR.
RSpec.describe Lattice::Grid::TreeSql, "#count" do
  let(:model) { Database.model(Database::SqliteRecord, "tree_path") }
  let(:columns) { Lattice::Grid::Column.list(Conformance.dataset("tree_path").fetch("columns")) }
  let(:context) { Lattice::Grid::Context.new(model.all, columns, request) }
  let(:config) { ActiveRecord::DatabaseConfigurations::HashConfig }
  let(:request) do
    Lattice::Grid::Request.parse({ "v" => 1, "range" => { "start" => 0, "end" => 10 }, "sort" => [], "filter" => nil,
                                   "group" => { "by" => [], "keys" => [] }, "aggregate" => [],
                                   "tree" => { "keys" => [2] } }, columns: columns).value
  end

  def count_sql(adapter)
    allow(model).to receive(:connection_db_config).and_return(instance_double(config, adapter: adapter))
    Arel::Visitors::MySQL.new(model.connection).compile(context.tree.count)
  end

  it "concatenates with CONCAT and casts the key to CHAR on MySQL" do
    expect(count_sql("trilogy")).to include("CONCAT(", "AS CHAR)")
  end
end
