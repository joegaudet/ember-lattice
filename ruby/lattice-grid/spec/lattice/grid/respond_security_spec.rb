# frozen_string_literal: true

require "json"

RSpec.describe Lattice::Grid, ".respond" do
  drop = "x'); DROP TABLE people; --"
  deep = { "column" => "name", "op" => "blank" }
  17.times { deep = { "op" => "not", "node" => deep } }
  attacks = {
    "SQL in a filter column name" => [{ "filter" => { "column" => "name; DROP TABLE people", "op" => "eq",
                                                      "value" => "x" } }, "unknown_column"],
    "SQL in a sort column name" => [{ "sort" => [{ "column" => "name DESC; --", "dir" => "asc" }] }, "unknown_column"],
    "SQL in an op" => [{ "filter" => { "column" => "name", "op" => "= 1 OR 1=1 --", "value" => "x" } }, "invalid"],
    "SQL in an aggregate fn" => [{ "aggregate" => [{ "column" => "salary", "fn" => "sum(1); --" }] }, "invalid"],
    "SQL in an output key" => [{ "aggregate" => [{ "column" => "salary", "fn" => "sum",
                                                   "as" => 'x" FROM people; --' }] }, "invalid"],
    "SQL as a cursor" => [{ "range" => { "after" => "1; DROP TABLE people", "limit" => 5 } }, "bad_cursor"],
    "an object in a cursor" => [{ "range" => { "after" => '[{"id":1}]', "limit" => 5 } }, "bad_cursor"],
    "a nested cursor" => [{ "range" => { "after" => "[[[[[1]]]]]", "limit" => 5 } }, "bad_cursor"],
    "a body of 2 MB" => ["x" * 2_000_000, "too_long"],
    "a list of 1001 values" => [{ "filter" => { "column" => "id", "op" => "in", "value" => Array.new(1001, 1) } },
                                "too_long"],
    "JSON 10000 levels deep" => [%({"v":1,"filter":#{'{"op":"not","node":' * 10_000}{}#{'}' * 10_000}}), "too_deep"],
    "a filter 17 levels deep" => [{ "filter" => deep }, "too_deep"]
  }
  data = {
    "a filter value" => { "filter" => { "column" => "name", "op" => "eq", "value" => drop } },
    "a contains value" => { "filter" => { "column" => "name", "op" => "contains", "value" => drop } },
    "a search term" => { "search" => drop },
    "a group key" => { "group" => { "by" => ["dept"], "keys" => [drop] } }
  }

  Database.models.each do |model|
    describe "security on #{model.connection.adapter_name}" do
      let(:table) { model }

      def body(request)
        return request if request.is_a?(String)

        JSON.generate(ParseFixtures.with("range", { "start" => 0, "end" => 100 }).merge(request))
      end

      def respond(request)
        columns = Conformance.dataset.fetch("columns")
        JSON.parse(JSON.generate(described_class.respond(table.all, body(request), columns: columns, key: "id")))
      end

      attacks.each do |name, (request, code)|
        it("rejects #{name}") { expect(respond(request)["errors"].map { |e| e["code"] }).to eq([code]) }
      end

      data.each do |name, request|
        it("treats SQL in #{name} as data") { expect(respond(request)["rows"]).to eq([]) }
      end

      it "treats SQL in a cursor value as data" do
        request = { "sort" => [{ "column" => "name", "dir" => "asc" }],
                    "range" => { "after" => JSON.generate(["x'); DROP TABLE people; --", 1]), "limit" => 5 } }
        expect(respond(request)["rows"].map { |r| r["name"] }).to eq([nil])
      end

      it "binds the largest allowed filter" do
        request = { "filter" => { "column" => "id", "op" => "in", "value" => Array.new(1000) { |i| i + 1 } } }
        expect(respond(request)["rows"].size).to eq(12)
      end

      it "keeps the table after every attack above" do
        expect(table.count).to eq(12)
      end
    end
  end
end
