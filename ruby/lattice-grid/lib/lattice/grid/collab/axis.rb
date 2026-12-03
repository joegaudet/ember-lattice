# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # One axis of a sheet: the live order, and the full order with the deleted IDs in their old
      # places (the tombstones). A port of `Axis` in packages/server/src/collab/model.ts.
      class Axis
        attr_reader :live, :all, :dead

        def initialize(live, all = nil)
          @live = live.dup
          @all = (all || live).dup
          @known = @all.to_set
          alive = live.to_set
          @dead = @all.reject { |id| alive.include?(id) }.to_set
        end

        def has?(id) = @known.include?(id) && !@dead.include?(id)

        def known?(id) = @known.include?(id)

        # The first live ID at or after `id` in the full order, or nil for the end.
        def next_live(id)
          @all.drop(@all.index(id)).find { |x| !@dead.include?(x) }
        end

        def insert(ids, before)
          [@live, @all].each { |list| list.insert(before.nil? ? list.size : list.index(before), *ids) }
          @known.merge(ids)
        end

        def remove(ids)
          @live.reject! { |id| ids.include?(id) }
          @dead.merge(ids)
        end
      end
    end
  end
end
