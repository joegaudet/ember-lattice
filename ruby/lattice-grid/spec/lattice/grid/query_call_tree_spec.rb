# frozen_string_literal: true

require "json"

# Tree data must keep the conditions of the caller scope in the chain and in the child counts.
RSpec.describe Lattice::Grid::Query, "#call" do
  Database.bases.each do |base|
    %w[tree_parent tree_path].each do |dataset|
      describe "tree data in a scope, #{dataset} on #{base.connection.adapter_name}" do
        let(:model) { Database.model(base, dataset) }
        let(:columns) { Conformance.dataset(dataset).fetch("columns") }

        def call(keys)
          request = { "v" => 1, "range" => { "start" => 0, "end" => 100 }, "sort" => [], "filter" => nil,
                      "group" => { "by" => [], "keys" => [] }, "aggregate" => [], "tree" => { "keys" => keys } }
          q = described_class.new(model.where(tenant: 1), columns: columns, key: "id")
          JSON.parse(JSON.generate(q.call(request))).fetch("rows")
        end

        after { model.update_all(tenant: 1) }

        it "does not count a child in another tenant" do
          model.where(id: 4).update_all(tenant: 2)
          expect(call([]).find { |r| r["id"] == 2 }["$count"]).to eq(1)
        end

        # Only a parent column has a chain of ancestors.
        next unless dataset == "tree_parent"

        it "finds no level under an ancestor in another tenant" do
          model.where(id: 2).update_all(tenant: 2)
          expect(call([2])).to eq([])
        end
      end
    end
  end
end
