# frozen_string_literal: true

require "action_cable"
require "action_cable/channel/test_case"
require "lattice/grid/collab/channel"

# The Action Cable class on the Action Cable connection stub (no Rails app, no server).
RSpec.describe Lattice::Grid::Collab::Channel do
  let(:server) do
    Lattice::Grid::Collab::DocServer.new(store: Lattice::Grid::Collab::MemoryStore.new, engine: lambda {
      Lattice::Grid::Collab::IronCalc.new
    })
                                    .tap do |s|
      s.create("d1",
               { "sheets" => [{ "id" => "s1", "name" => "Sheet1",
                                "rows" => ["r1"], "cols" => ["c1"], "cells" => [] }] })
    end
  end
  let(:connection) { ActionCable::Channel::ConnectionStub.new }

  around do |example|
    described_class.collab_server = server
    example.run
  ensure
    described_class.collab_server = nil
  end

  it "joins through perform and transmits the snapshot" do
    channel = described_class.new(connection, "{}").tap(&:subscribe_to_channel)
    channel.perform_action({ "action" => "receive", "v" => 1, "type" => "join", "docId" => "d1", "clientId" => "a",
                             "sinceSeq" => nil })
    expect(connection.transmissions.filter_map { |t| t.dig("message", "type") }).to eq(["snapshot"])
  end

  it "lets a client call only the receive action" do
    expect(described_class.action_methods.to_a).to eq(["receive"])
  end
end
