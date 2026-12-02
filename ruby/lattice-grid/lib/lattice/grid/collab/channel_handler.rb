# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # The message handling of the Action Cable channel, with no dependency on Rails. A port of
      # `attachSocket` in packages/server/src/collab/socket.ts. The including class gives
      # `transmit(message)` (as `ActionCable::Channel::Base` does) and `collab_server`.
      #
      # Authenticate the connection before it subscribes: the server trusts the client ID of the
      # join. Action Cable parses the JSON before `receive`, so the size check here is a second
      # limit; also limit the frame size in the proxy.
      #
      # Action Cable runs the commands of one connection on a pool of threads, so they can run
      # out of order: a message can run before `subscribed`, and a submit sent after a join can
      # run before it. A lock runs the messages of one channel one at a time, and the channel
      # holds each message that runs before the first join until that join is done.
      module ChannelHandler
        MAX_BYTES = 1_000_000
        # The messages that a channel holds until its first join. When more wait, all go on at once
        # (and get `not_joined`), so a client that never joins cannot fill the memory.
        HOLD_MAX = 100
        LOCKS = Mutex.new

        # The only public method: Action Cable lets a client call each public method as an action.
        def receive(data)
          return collab_reject("too_large") if JSON.generate(data).bytesize > collab_max_bytes

          # `perform` adds the "action" key; the wire format does not know it.
          message = data.is_a?(Hash) ? data.except("action") : data
          collab_lock.synchronize { collab_deliver(message) }
        rescue JSON::GeneratorError
          collab_reject("bad_message")
        end

        private

        def subscribed
          collab_lock.synchronize { collab }
        end

        def unsubscribed
          collab_lock.synchronize do
            @collab&.close
            @collab_held = nil
          end
        end

        def collab_max_bytes = MAX_BYTES
        def collab_hold_max = HOLD_MAX

        def collab = @collab ||= collab_server.connect { |message| transmit(message) }

        def collab_lock = @collab_lock || LOCKS.synchronize { @collab_lock ||= Mutex.new }

        def collab_deliver(message)
          join = message.is_a?(Hash) && message["type"] == "join"
          held = (@collab_held ||= [])
          return collab_hold(held, message) unless join || @collab_joined

          collab.receive(message)
          return unless join

          @collab_joined = true
          collab_flush(held)
        end

        def collab_hold(held, message)
          held << message
          collab_flush(held) if held.length > collab_hold_max
        end

        def collab_flush(held)
          @collab_held = []
          held.each { |m| collab.receive(m) }
        end

        def collab_reject(reason)
          transmit({ "v" => 1, "type" => "reject", "docId" => "", "opId" => nil, "reason" => reason })
        end
      end
    end
  end
end
