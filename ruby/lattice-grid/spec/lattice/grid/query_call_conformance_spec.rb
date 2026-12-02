# frozen_string_literal: true

require "json"

# Runs every case of packages/protocol/conformance/cases.v1.json on each test database.
RSpec.describe Lattice::Grid::Query, "#call" do
  Database.bases.each do |base|
    describe "conformance on #{base.connection.adapter_name}" do
      let(:database) { base }

      def query(dataset)
        described_class.new(Database.model(database, dataset).all,
                            columns: Conformance.dataset(dataset).fetch("columns"), key: "id")
      end

      Conformance.cases.each do |test_case|
        it test_case.fetch("name") do
          q = query(test_case.fetch("dataset"))
          expect(Compare.check(test_case) { |request| JSON.parse(JSON.generate(q.call(request))) }).to eq([])
        end
      end
    end
  end
end
