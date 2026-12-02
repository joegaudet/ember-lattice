# frozen_string_literal: true

require "lattice/grid/collab"

# One client link of a collab spec, with its inbox.
class CollabTestClient
  attr_reader :inbox, :conn

  def initialize(server, client_id)
    @inbox = []
    @client_id = client_id
    @count = 0
    @conn = server.connect { |m| @inbox << JSON.parse(JSON.generate(m)) }
  end

  def join(since_seq = 0)
    conn.receive(CollabHelpers.join_message(@client_id, since_seq))
    self
  end

  def submit(ops, base_seq = 0, op_id = "#{@client_id}-#{@count += 1}")
    conn.receive(CollabHelpers.submit_message(@client_id, op_id, base_seq, ops))
  end

  def send_message(message) = conn.receive(message)
  def types = inbox.map { |m| m["type"] }
end

# Docs, ops and messages for the collab specs.
module CollabHelpers
  module_function

  def join_message(client_id, since_seq = 0, doc_id = "d1")
    { "v" => 1, "type" => "join", "docId" => doc_id, "clientId" => client_id, "sinceSeq" => since_seq }
  end

  def submit_message(client_id, op_id, base_seq, ops)
    { "v" => 1, "type" => "submit", "docId" => "d1", "clientId" => client_id, "opId" => op_id, "baseSeq" => base_seq,
      "ops" => ops }
  end

  def presence_message(cursor, selection = nil, editing = nil)
    { "v" => 1, "type" => "presence", "docId" => "d1", "cursor" => cursor, "selection" => selection,
      "editing" => editing }
  end

  def set(row, col, value) = { "type" => "setCell", "sheet" => "s1", "row" => row, "col" => col, "value" => value }
  def formula(row, col, text) = { "type" => "setCell", "sheet" => "s1", "row" => row, "col" => col, "formula" => text }
  def at(row, col) = { "row" => row, "col" => col }

  def area(start_row, start_col, end_row, end_col)
    { "sheet" => "s1", "start" => at(start_row, start_col), "end" => at(end_row, end_col) }
  end

  def doc(rows = %w[r1 r2 r3 r4], cols = %w[c1 c2], cells = [])
    { "sheets" => [{ "id" => "s1", "name" => "Sheet1", "rows" => rows, "cols" => cols, "cells" => cells }] }
  end

  def base_doc
    doc(%w[r1 r2 r3 r4], %w[c1 c2],
        [at("r1", "c1").merge("value" => 2), at("r2", "c1").merge("value" => 3),
         at("r4", "c1").merge("formula" => "=SUM({{c1,r1:c1,r3}})")])
  end

  def server(store = Lattice::Grid::Collab::MemoryStore.new, snapshot_every: 100)
    Lattice::Grid::Collab::DocServer.new(store: store, engine: -> { Lattice::Grid::Collab::IronCalc.new },
                                         snapshot_every: snapshot_every)
  end

  def cell_of(doc, row, col) = doc["sheets"][0]["cells"].find { |c| c["row"] == row && c["col"] == col }
end

# Replays the Node fixture (spec/fixtures/collab/collab.json) on the Ruby server.
module CollabFixture
  module_function

  def data = @data ||= JSON.parse(File.read(File.expand_path("../fixtures/collab/collab.json", __dir__)))

  # The order of `changes` is not part of the protocol; the two engines read cells in a different order.
  def normal(value)
    case value
    when Array then value.map { |v| normal(v) }
    when Hash then value.to_h { |k, v| [k, k == "changes" ? sorted(normal(v)) : normal(v)] }
    else value
    end
  end

  def sorted(changes) = changes.sort_by { |c| c.values_at("sheet", "row", "col") }

  def run(scenario)
    server = CollabHelpers.server(snapshot_every: scenario["snapshotEvery"])
    server.create("d1", scenario["doc"])
    inboxes = play(server, scenario["steps"])
    out = { "inboxes" => inboxes, "snapshot" => server.snapshot("d1"), "history" => server.history("d1"),
            "docAt" => scenario["docAt"].map { |x| { "seq" => x["seq"], "doc" => server.doc_at("d1", x["seq"]) } } }
    normal(JSON.parse(JSON.generate(out)))
  end

  def play(server, steps)
    links = { conns: {}, inboxes: Hash.new { |h, k| h[k] = [] } }
    steps.each { |kind, client, message| step(server, links, kind, client, message) }
    links[:inboxes]
  end

  def step(server, links, kind, client, message)
    inbox = links[:inboxes][client]
    case kind
    when "connect" then links[:conns][client] = server.connect { |m| inbox << JSON.parse(JSON.generate(m)) }
    when "send" then links[:conns][client].receive(message)
    else links[:conns][client].close
    end
  end
end
