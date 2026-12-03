# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # One client link to a `DocServer`. The transport calls `receive` for each parsed JSON
      # message and `close` at the end. `receive` never raises.
      class Connection
        ACTIONS = { "submit" => :submit, "presence" => :presence }.freeze

        attr_reader :client_id, :name

        def initialize(server, send)
          @server = server
          @send = send
          @lock = Mutex.new
        end

        # Takes one parsed JSON message. The messages of one link run one at a time.
        def receive(input)
          @lock.synchronize { handle(input) }
          nil
        end

        def close
          @lock.synchronize do
            doc = @doc
            next if doc.nil? || @client_id.nil?

            @doc = nil
            doc.lock.synchronize { @server.leave(self, doc) }
          end
        end

        # Used by `DocServer`.
        def send_message(message) = @send.call(message)

        def attach(doc, client_id, name)
          @doc = doc
          @client_id = client_id
          @name = name
        end

        private

        def handle(input)
          parsed = Wire.parse(input)
          return route(parsed.message) if parsed.ok?

          doc_id = input.is_a?(Hash) && input["docId"].is_a?(String) ? input["docId"] : ""
          send_message(@server.reject(doc_id, nil, "bad_message"))
        end

        def route(message)
          doc = @server.open_doc(message["docId"]) or return refuse(message, "unknown_doc")
          return doc.lock.synchronize { @server.join(self, doc, message) } if message["type"] == "join"
          return refuse(message, "not_joined") unless joined?(doc, message)

          doc.lock.synchronize { @server.public_send(ACTIONS.fetch(message["type"]), self, doc, message) }
        rescue StandardError
          refuse(message, "server_error")
        end

        def refuse(message, reason) = send_message(@server.reject(message["docId"], message["opId"], reason))

        def joined?(doc, message)
          @doc.equal?(doc) && (message["type"] != "submit" || message["clientId"] == @client_id)
        end
      end
    end
  end
end
