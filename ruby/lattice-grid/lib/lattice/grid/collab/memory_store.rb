# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # A store in memory, for tests and for one process. A port of `createMemoryStore` in
      # packages/server/src/collab/store.ts.
      #
      # The store interface (implement these four methods for a database store):
      #
      # - `append(doc_id, entry)`: adds one log entry,
      #   `{ "seq", "clientId", "opId", "ops", "changes" }`.
      # - `entries(doc_id, after_seq, up_to_seq = nil)`: the entries with
      #   `after_seq < seq <= up_to_seq`, in order.
      # - `save_snapshot(doc_id, snapshot)`: keeps `{ "seq", "doc", "axes" }`.
      # - `snapshot(doc_id, at_or_before = nil)`: the last snapshot with `seq <= at_or_before`
      #   (default: the last one), or nil. A doc exists when it has a snapshot.
      #
      # The server calls the store for one doc one call at a time. It can call it for two docs at
      # the same time from two threads.
      class MemoryStore
        def initialize
          @logs = Hash.new { |h, k| h[k] = [] }
          @snapshots = Hash.new { |h, k| h[k] = [] }
          @lock = Mutex.new
        end

        def append(doc_id, entry)
          @lock.synchronize { @logs[doc_id] << copy(entry) }
          nil
        end

        def entries(doc_id, after_seq, up_to_seq = nil)
          @lock.synchronize do
            copy(@logs.fetch(doc_id, []).select do |e|
              e["seq"] > after_seq && (up_to_seq.nil? || e["seq"] <= up_to_seq)
            end)
          end
        end

        def save_snapshot(doc_id, snapshot)
          @lock.synchronize do
            list = @snapshots[doc_id]
            list << copy(snapshot)
            list.sort_by! { |s| s["seq"] }
          end
          nil
        end

        def snapshot(doc_id, at_or_before = nil)
          @lock.synchronize do
            found = @snapshots.fetch(doc_id, []).select { |s| at_or_before.nil? || s["seq"] <= at_or_before }.last
            found && copy(found)
          end
        end

        private

        def copy(value) = Marshal.load(Marshal.dump(value))
      end
    end
  end
end
