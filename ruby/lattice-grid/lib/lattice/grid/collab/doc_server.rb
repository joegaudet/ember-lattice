# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # The op log server for sheet docs (plan 8.4, ADR 0016): a port of `createDocServer` in
      # packages/server/src/collab/server.ts. The server holds the truth. It orders the submits,
      # applies each op that still fits the current state, recalcs with the engine and sends the
      # applied ops and the changes to every client. It has no transport: see `Channel`.
      #
      # Thread safety: each open doc has a lock, so the submits of one doc run one at a time.
      class DocServer
        # One open doc. `done` maps `[clientId, opId]` to its seq, so a resent submit applies once.
        OpenDoc = Struct.new(:id, :seq, :model, :engine, :done, :conns, :presence, :lock)

        # `engine` makes a new engine for each open doc, for example `-> { IronCalc.new }`.
        def initialize(store:, engine:, snapshot_every: 100)
          @store = store
          @engine = engine
          @snapshot_every = snapshot_every
          @docs = {}
          @lock = Mutex.new
        end

        # Makes a new doc at seq 0.
        def create(doc_id, doc)
          model = DocModel.new(doc)
          @store.save_snapshot(doc_id, { "seq" => 0, "doc" => model.to_doc, "axes" => model.axes })
        end

        # A new client link. The block takes each server message (a Hash with String keys).
        def connect(&send) = Connection.new(self, send)

        # The current doc, with the computed values: `{ "seq", "doc" }`.
        def snapshot(doc_id)
          doc = open_doc(doc_id) or raise ArgumentError, %(Lattice: no doc "#{doc_id}")
          doc.lock.synchronize { { "seq" => doc.seq, "doc" => doc.model.to_doc } }
        end

        # The op log: the version history.
        def history(doc_id) = @store.entries(doc_id, 0)

        # The doc as it was after `seq`, from the nearest snapshot and the log.
        def doc_at(doc_id, seq)
          built = rebuild(doc_id, seq) or raise ArgumentError, %(Lattice: no doc "#{doc_id}" at seq #{seq})
          built[0].to_doc
        end

        # The open doc, or nil when the doc does not exist. Used by `Connection`.
        def open_doc(doc_id)
          @lock.synchronize { @docs[doc_id] ||= load_doc(doc_id) }
        end

        private

        def load_doc(doc_id)
          model, seq = rebuild(doc_id)
          return unless model

          engine = @engine.call
          engine.load(model.sheet_doc)
          model.take(engine.values)
          # All entries, so a resend after a restart applies once also when a snapshot holds it.
          done = @store.entries(doc_id, 0).to_h { |e| [[e["clientId"], e["opId"]], e["seq"]] }
          OpenDoc.new(doc_id, seq, model, engine, done, [], {}, Monitor.new)
        end

        def rebuild(doc_id, up_to = nil)
          snap = @store.snapshot(doc_id, up_to) or return
          model = DocModel.new(snap["doc"], snap["axes"])
          entries = @store.entries(doc_id, snap["seq"], up_to)
          entries.each { |entry| replay(model, entry) }
          [model, entries.last&.fetch("seq") || snap["seq"]]
        end

        def replay(model, entry)
          read = {}
          entry["ops"].each { |operation| model.apply(operation, read) }
          model.take(entry["changes"])
        end
      end
    end
  end
end
