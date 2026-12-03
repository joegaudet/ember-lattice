# frozen_string_literal: true

# The message handling of the Action Cable channel, without Rails: a fake channel gives
# `transmit`, as `ActionCable::Channel::Base` does. A port of tests/collab/socket.test.ts.
RSpec.describe Lattice::Grid::Collab::ChannelHandler do
  include CollabHelpers

  let(:fake_channel) do
    Class.new do
      include Lattice::Grid::Collab::ChannelHandler

      attr_reader :sent

      def initialize(server)
        @sent = []
        @server = server
      end

      def transmit(message) = @sent << JSON.parse(JSON.generate(message))

      private

      def collab_server = @server
      def collab_max_bytes = 1000
      def collab_hold_max = 2
    end
  end
  let(:doc_server) { server.tap { |s| s.create("d1", doc(["r1"], ["c1"])) } }
  let(:first) { channel }

  def channel = fake_channel.new(doc_server).tap { |c| c.send(:subscribed) }
  def put(value, op_id, base_seq) = submit_message("a", op_id, base_seq, [set("r1", "c1", value)])
  def seqs(chan) = chan.sent.map { |m| m.values_at("type", "seq") }

  it "serves the collab messages, with the action key of perform removed" do
    [join_message("a", nil).merge("action" => "receive"), put(4, "a1", 0)].each { |m| first.receive(m) }
    expect(seqs(first)).to eq([["snapshot", 0], ["ops", 1]])
  end

  it "rejects a message larger than the limit before it parses it" do
    first.receive({ "pad" => "x" * 2000 })
    expect(first.sent).to eq([{ "v" => 1, "type" => "reject", "docId" => "", "opId" => nil, "reason" => "too_large" }])
  end

  context "when a client leaves and comes back" do
    let(:watcher) { channel.tap { |c| c.receive(join_message("b", nil)) } }

    before do
      [join_message("a", nil), put(4, "a1", 0)].each { |m| first.receive(m) }
      watcher
      first.send(:unsubscribed)
    end

    it "sends leave to the other clients on unsubscribe" do
      expect(watcher.sent.last).to eq({ "v" => 1, "type" => "leave", "docId" => "d1", "clientId" => "a" })
    end

    it "takes a join and the waiting submits at once" do
      again = channel
      [join_message("a", 1), put(5, "a2", 1)].each { |m| again.receive(m) }
      expect(seqs(again)).to eq([["ops", 2]])
    end

    # The Action Cable worker pool runs the messages of one connection on many threads, so a
    # submit sent after the join can run first.
    it "holds a submit that runs before the join, and applies it after the join" do
      again = channel
      [put(5, "a2", 1), join_message("a", 1)].each { |m| again.receive(m) }
      expect(seqs(again)).to eq([["ops", 2]])
    end
  end

  it "serves a message that runs before subscribed, with one connection" do
    early = fake_channel.new(doc_server)
    early.receive(join_message("a", nil))
    early.send(:subscribed)
    early.receive(put(4, "a1", 0))
    expect(seqs(early)).to eq([["snapshot", 0], ["ops", 1]])
  end

  it "sends the held messages on when more wait than the limit, so a client that never joins gets a reject" do
    3.times { |i| first.receive(put(i, "a#{i}", 0)) }
    expect(first.sent.map { |m| m["reason"] }).to eq(%w[not_joined not_joined not_joined])
  end

  it "runs the messages of one channel one at a time on many threads" do
    chan = channel
    threads = [join_message("a", nil), put(4, "a1", 0)].map { |m| Thread.new { chan.receive(m) } }
    threads.each(&:join)
    expect(seqs(chan)).to eq([["snapshot", 0], ["ops", 1]])
  end
end
