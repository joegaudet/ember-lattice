# frozen_string_literal: true

# A port of packages/server/tests/collab/server.test.ts. The helpers are in spec/support/collab.rb.
RSpec.describe Lattice::Grid::Collab::DocServer do
  include CollabHelpers

  let(:store) { Lattice::Grid::Collab::MemoryStore.new }
  let(:snapshot_every) { 100 }
  let(:subject_server) { server(store, snapshot_every: snapshot_every).tap { |s| s.create("d1", base_doc) } }
  let(:a) { client("a") }
  let(:b) { client("b") }

  def client(id, since_seq = 0) = CollabTestClient.new(subject_server, id).join(since_seq)
  def snapshot_doc = subject_server.snapshot("d1")["doc"]
  def computed(doc, row, col) = cell_of(doc, row, col)["computed"]
  def delete_rows(*ids) = { "type" => "deleteRows", "sheet" => "s1", "ids" => ids }

  it "sends a snapshot with computed values on join" do
    snap = client("a", nil).inbox
    expect([snap.size, snap[0]["type"], snap[0]["seq"],
            computed(snap[0]["doc"], "r4", "c1")]).to eq([1, "snapshot", 0, 5])
  end

  it "orders submits, recalcs and sends the ops to every client" do
    [a, b].each(&:inbox)
    a.submit([set("r3", "c1", 10)])
    expected = { "type" => "ops", "seq" => 1, "clientId" => "a", "opId" => "a-1", "ops" => [set("r3", "c1", 10)],
                 "changes" => include({ "sheet" => "s1", "row" => "r4", "col" => "c1", "value" => 15 }) }
    expect([a.inbox.last, b.inbox.last]).to all(include(expected))
  end

  it "keeps the engine value of a formula cell that a batch first set to a plain value" do
    a.submit([formula("r3", "c2", "={{c1,r1}}*2")])
    a.submit([set("r3", "c2", 9), formula("r3", "c2", "={{c1,r1}}*2")], 1)
    expect([computed(snapshot_doc, "r3", "c2"), computed(subject_server.doc_at("d1", 2), "r3", "c2")]).to eq([4, 4])
  end

  it "keeps the last write to one cell in server order" do
    b.submit([set("r1", "c2", 1)])
    a.submit([set("r1", "c2", 2)])
    expect(cell_of(snapshot_doc, "r1", "c2")["value"]).to eq(2)
  end

  context "when a row is deleted" do
    before do
      [a, b].each(&:inbox)
      a.submit([delete_rows("r2")])
      b.submit([set("r2", "c2", 7), set("r1", "c2", 8)])
    end

    it "drops an edit to the deleted row" do
      expect(b.inbox.last).to include("type" => "ops", "seq" => 2, "ops" => [set("r1", "c2", 8)])
    end

    it "rejects a submit with no op left" do
      b.submit([set("r2", "c2", 9)])
      expect([b.inbox.last, subject_server.snapshot("d1")["seq"]])
        .to match([include("type" => "reject", "opId" => "b-2", "reason" => "conflict"), 2])
    end
  end

  context "when a late submit names deleted rows" do
    before do
      a.submit([delete_rows("r2", "r3")])
      b.submit([{ "type" => "insertRows", "sheet" => "s1", "ids" => ["n1"], "before" => "r3" },
                formula("r1", "c2", "=SUM({{c1,r1:c1,r3}})"),
                { "type" => "merge", "range" => area("r2", "c1", "r4", "c2") }])
    end

    it "moves the insert, the range end and the merge to live rows" do
      ops = b.inbox.last["ops"]
      expect([ops[0]["before"], ops[1]["formula"],
              ops[2]["range"]["start"]["row"]]).to eq(["r4", "=SUM({{c1,r1:c1,r1}})", "n1"])
    end

    it "keeps the rows and the merge in the doc" do
      expect(snapshot_doc["sheets"][0].values_at("rows",
                                                 "merges")).to eq([%w[r1 n1 r4],
                                                                   [{ "start" => at("n1", "c1"),
                                                                      "end" => at("r4", "c2") }]])
    end
  end

  context "when the engine fails on an op" do
    before { a.submit([{ "type" => "setName", "name" => "Bad", "ref" => "((((" }]) }

    it "rejects the submit as invalid" do
      expect(a.inbox.last).to include("type" => "reject", "opId" => "a-1", "reason" => "invalid")
    end

    it "keeps the model equal to the log" do
      a.submit([formula("r1", "c2", "=((((")])
      a.submit([set("r3", "c1", 10)])
      expect([a.types.last(2), snapshot_doc,
              computed(snapshot_doc, "r4", "c1")]).to eq([%w[ops ops], subject_server.doc_at("d1", 2), 15])
    end
  end

  it "rejects a bad message, a submit before join and an unknown doc" do
    stranger = CollabTestClient.new(subject_server, "x")
    stranger.send_message({ "v" => 1, "type" => "nope" })
    stranger.submit([])
    stranger.send_message(join_message("x", nil, "nope"))
    expect(stranger.inbox.map { |m| m["reason"] }).to eq(%w[bad_message not_joined unknown_doc])
  end

  it "rejects a submit with another client ID than the join" do
    a.send_message(submit_message("b", "b1", 0, []))
    expect(a.inbox.last).to include("type" => "reject", "reason" => "not_joined")
  end

  context "when a client reconnects" do
    before do
      a.submit([set("r1", "c2", 1)], 0, "a-x")
      a.submit([set("r1", "c2", 2)], 0, "a-y")
      a.conn.close
    end

    it "sends the missed ops" do
      expect(client("a", 1).inbox.map { |m| m["seq"] }).to eq([2])
    end

    it "applies a resent submit once and acks it again" do
      again = client("a", 1)
      again.submit([set("r1", "c2", 2)], 1, "a-y")
      expect(again.inbox.last).to eq({ "v" => 1, "type" => "ack", "docId" => "d1", "opId" => "a-y", "seq" => 2 })
    end
  end

  context "with a snapshot each 2 ops" do
    let(:snapshot_every) { 2 }

    before { (1..5).each { |i| a.submit([set("r1", "c2", i)], i - 1) } }

    it "takes a snapshot every N ops and keeps the history" do
      expect([store.snapshot("d1")["seq"], subject_server.history("d1").map do |e|
        e["seq"]
      end]).to eq([4, [1, 2, 3, 4, 5]])
    end

    it "rebuilds the doc at any seq from the log" do
      docs = [3, 0].map { |seq| subject_server.doc_at("d1", seq) }
      expect([cell_of(docs[0], "r1", "c2")["value"], cell_of(docs[1], "r1", "c2")]).to eq([3, nil])
    end

    it "loads the snapshot and the log after it in a new server on the same store" do
      snap = server(store).snapshot("d1")
      expect([snap["seq"], cell_of(snap["doc"], "r1", "c2")["value"]]).to eq([5, 5])
    end
  end

  context "with presence" do
    def cursor = { "sheet" => "s1", "row" => "r1", "col" => "c1" }

    before do
      [a, b].each(&:inbox)
      a.send_message(presence_message(cursor, nil, cursor))
    end

    it "sends presence to the other clients only" do
      expect([b.inbox.last,
              a.types]).to match([include("type" => "presence", "clientId" => "a", "editing" => cursor), []])
    end

    it "sends the presence of the others on join" do
      expect(client("c").inbox.find { |m| m["type"] == "presence" }).to include("clientId" => "a", "cursor" => cursor)
    end

    it "sends a leave on close" do
      a.conn.close
      expect(b.inbox.last).to eq({ "v" => 1, "type" => "leave", "docId" => "d1", "clientId" => "a" })
    end
  end

  it "raises for the snapshot of an unknown doc" do
    expect { subject_server.snapshot("nope") }.to raise_error(ArgumentError, /no doc "nope"/)
  end
end
