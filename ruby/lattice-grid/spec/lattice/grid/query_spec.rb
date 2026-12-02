# frozen_string_literal: true

require "json"

RSpec.describe Lattice::Grid::Query, :aggregate_failures do
  Database.models.each do |model|
    describe model.connection.adapter_name do
      let(:columns) { Conformance.dataset.fetch("columns") }
      let(:query) { described_class.new(model.all, columns: columns, key: "id") }
      let(:base) do
        { "v" => 1, "range" => { "start" => 0, "end" => 100 }, "sort" => [], "filter" => nil,
          "group" => { "by" => [], "keys" => [] }, "aggregate" => [] }
      end
      let(:canary) do
        {
          "filter" => { "op" => "or", "nodes" => [
            { "column" => "name", "op" => "eq", "value" => "CANARYeq" },
            { "column" => "name", "op" => "contains", "value" => "CANARYlike%_" },
            { "column" => "hired", "op" => "gt", "value" => "1999-09-09" }
          ] },
          "search" => "CANARYsearch",
          "group" => { "by" => %w[dept region], "keys" => ["CANARYkey"] },
          "aggregate" => [{ "column" => "salary", "fn" => "sum", "as" => "CANARYalias" },
                          { "column" => "name", "fn" => "first" }],
          "pivot" => { "by" => ["active"], "values" => [{ "column" => "salary", "fn" => "max" }] },
          "sort" => [{ "column" => "region", "dir" => "desc" }],
          "range" => { "after" => '["CANARYcursor"]', "limit" => 5 }
        }
      end

      def call(request, scope = nil)
        q = scope ? described_class.new(scope, columns: columns, key: "id") : query
        JSON.parse(JSON.generate(q.call(base.merge(request))))
      end

      def ids(request)
        call(request).fetch("rows").map { |r| r["id"] }
      end

      def statements(&block)
        sql = []
        callback = ->(*, payload) { sql << payload unless payload[:name] == "SCHEMA" }
        ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
        sql
      end

      it "compares a number column with a fractional value" do
        expect(ids("filter" => { "column" => "salary", "op" => "gt", "value" => 74.5 })).to eq([1, 2, 4, 6, 7, 11, 12])
      end

      it "compares dates as instants, also when the value has a time of day" do
        filter = { "column" => "hired", "op" => "gte", "value" => "2021-11-30T12:00:00Z" }
        expect(ids("filter" => filter)).to eq([8, 11])
        filter = { "column" => "hired", "op" => "gte", "value" => "2021-11-30T01:00:00+02:00" }
        expect(ids("filter" => filter)).to eq([5, 8, 11])
      end

      it "keeps the conditions of the scope" do
        model.where(id: 3).update_all(tenant: 2)
        expect(call({}, model.where(tenant: 1)).fetch("rows").size).to eq(11)
      ensure
        model.where(id: 3).update_all(tenant: 1)
      end

      def by_name(range)
        call("range" => range.merge("limit" => 4), "sort" => [{ "column" => "name", "dir" => "asc" }])
      end

      # Follows `cursor.next` to the end, and gives the ids of all the rows.
      def walk(request)
        res = call(request)
        ids = res["rows"].map { |r| r["id"] }
        after = res.dig("cursor", "next")
        after ? ids + walk(request.merge("range" => request["range"].merge("after" => after))) : ids
      end

      it "pages back with a before cursor" do
        first = by_name({})
        second = by_name("after" => first["cursor"]["next"])
        back = by_name("before" => second["cursor"]["prev"])
        expect([back["rows"], back["cursor"].keys]).to eq([first["rows"], ["next"]])
      end

      it "walks with a cursor when the projection leaves out a sort column" do
        request = { "range" => { "limit" => 3 }, "columns" => ["name"],
                    "sort" => [{ "column" => "salary", "dir" => "desc", "nulls" => "first" }] }
        expect(walk(request)).to eq([3, 10, 11, 1, 7, 2, 12, 4, 6, 9, 5, 8])
      end

      it "rejects a cursor value of the wrong type for its sort column" do
        res = call("range" => { "after" => '["x"]', "limit" => 2 })
        expect(res["errors"].map { |e| e["code"] }).to eq(["bad_cursor"])
        res = call("range" => { "after" => "[1, 2]", "limit" => 2 })
        expect(res["errors"].map { |e| e["code"] }).to eq(["bad_cursor"])
      end

      it "returns the errors of a bad request" do
        res = call("filter" => { "column" => "password", "op" => "eq", "value" => "x" })
        expect(res).to eq("errors" => [{ "path" => "filter.column", "code" => "unknown_column",
                                         "message" => 'unknown column "password"' }])
      end

      it "counts only when asked or on the last page" do
        sql = statements { call("range" => { "start" => 0, "end" => 3 }) }
        expect(sql.size).to eq(1)
        sql = statements { call("range" => { "start" => 0, "end" => 3 }, "count" => true) }
        expect(sql.size).to eq(2)
      end

      it "pivots with FILTER on Postgres and with CASE on other databases" do
        request = { "pivot" => { "by" => ["region"], "values" => [{ "column" => "salary", "fn" => "sum" }] } }
        sql = statements { call(request) }.map { |p| p[:sql] }.join("\n")
        expect(sql).to include(Database.postgres_model?(model) ? "FILTER (WHERE" : "CASE WHEN")
      end

      it "puts no client string into the SQL text" do
        sql = statements { call(canary) }.map { |p| p[:sql] }
        expect([sql.size, sql.join("\n")]).to match([be_positive, satisfy { |text| !text.match?(/canary|1999/i) }])
      end

      it "binds every client value" do
        binds = statements { call(canary) }.flat_map { |p| p[:binds].map(&:value) }.join(" ")
        expect(binds).to include("CANARYeq", "CANARYlike", "CANARYsearch", "CANARYkey", "CANARYcursor")
      end
    end
  end
end
