# frozen_string_literal: true

require "action_cable"
require "lattice/grid/collab"

module Lattice
  module Grid
    module Collab
      # An Action Cable channel for the collab server. Load it with
      # `require "lattice/grid/collab/channel"` in a Rails app:
      #
      #   Lattice::Grid::Collab::Channel.collab_server = Lattice::Grid::Collab::DocServer.new(
      #     store: MyStore.new, engine: -> { Lattice::Grid::Collab::IronCalc.new }
      #   )
      #
      # To use your own `ApplicationCable::Channel`, include `ChannelHandler` and define
      # `collab_server` there.
      class Channel < ActionCable::Channel::Base
        include ChannelHandler

        class << self
          attr_accessor :collab_server
        end

        private

        def collab_server = self.class.collab_server || Channel.collab_server
      end
    end
  end
end
