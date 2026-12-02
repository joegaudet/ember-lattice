# frozen_string_literal: true

module Lattice
  module Grid
    module Collab
      # A port of `parseClientMessage` in packages/server/src/collab/wire.ts: the trust boundary
      # of the collab server. It never raises. It gives a fresh copy with String keys that holds
      # only the known keys. The codes, the limits and the messages are the TypeScript ones.
      class Wire
        # The result of a parse: a message, or an error text.
        Result = Data.define(:message, :error) do
          def ok? = error.nil?
        end

        # A bad message. The parser stops at the first one, as the TypeScript parser does.
        class Bad < StandardError; end

        ID = /\A[A-Za-z0-9_.-]+\z/
        ID_TEXT = "/^[\\w.-]+$/"
        SHEET_NAME = %r{\A[^\[\]:*?/\\']{1,31}\z}
        NAME = /\A[A-Za-z_\\][A-Za-z0-9_.]{0,254}\z/
        ERRORS = %w[#NULL! #DIV/0! #VALUE! #REF! #NAME? #NUM! #N/A].freeze
        STYLE_FLAGS = %w[bold italic underline strike wrap].freeze
        ALIGN = %w[left center right].freeze
        VALIGN = %w[top middle bottom].freeze
        SIDES = %w[top right bottom left].freeze
        MAX_SAFE = (2**53) - 1

        def self.parse(input)
          Result.new(message: new.message(input), error: nil)
        rescue Bad => e
          Result.new(message: nil, error: e.message)
        rescue StandardError
          # A deep value can raise something else; it is still a bad message.
          Result.new(message: nil, error: "the message is not valid")
        end

        def message(input)
          fail!("the message must be an object") unless input.is_a?(Hash)
          fail!("v must be #{VERSION}") unless input["v"] == VERSION && input["v"].is_a?(Numeric)
          case input["type"]
          when "join" then join(input)
          when "submit" then submit(input)
          when "presence" then presence(input)
          else fail!("type is not a known message type")
          end
        end

        private

        def join(input)
          o = obj(input, "join", %w[v type docId clientId sinceSeq], %w[name])
          out = { "v" => 1, "type" => "join" }.merge(ids_of(o, %w[docId clientId]),
                                                     "sinceSeq" => nullable(o["sinceSeq"]) { |x| seq(x, "sinceSeq") })
          out["name"] = short(o["name"], "name") if o.key?("name")
          out
        end

        def submit(input)
          o = obj(input, "submit", %w[v type docId clientId opId baseSeq ops])
          ops = op_list(o["ops"])
          { "v" => 1, "type" => "submit" }.merge(ids_of(o, %w[docId clientId opId]),
                                                 "baseSeq" => seq(o["baseSeq"], "baseSeq"),
                                                 "ops" => ops.each_with_index.map { |x, i| op(x, "ops[#{i}]") })
        end

        def op_list(input)
          fail!("ops must be a list") unless input.is_a?(Array)
          fail!("ops has more than #{LIMITS[:maxOps]} items") if input.size > LIMITS[:maxOps]
          input
        end

        def ids_of(input, keys) = keys.to_h { |k| [k, id(input[k], k)] }

        def presence(input)
          o = obj(input, "presence", %w[v type docId cursor selection editing])
          { "v" => 1, "type" => "presence", "docId" => id(o["docId"], "docId"),
            "cursor" => nullable(o["cursor"]) { |x| cell(x, "cursor") },
            "selection" => nullable(o["selection"]) { |x| range(x, "selection") },
            "editing" => nullable(o["editing"]) { |x| cell(x, "editing") } }
        end

        def fail!(message)
          raise Bad, message
        end

        def nullable(input)
          input.nil? ? nil : yield(input)
        end

        # A Hash with only the keys in `required` and `optional`.
        def obj(input, path, required, optional = [])
          fail!("#{path} must be an object") unless input.is_a?(Hash)
          known = required + optional
          input.each_key { |k| fail!("#{path}.#{k} is not known") unless known.include?(k) }
          required.each { |k| fail!("#{path}.#{k} is missing") unless input.key?(k) }
          input
        end

        def text(input, path, max)
          fail!("#{path} must be a string") unless input.is_a?(String)
          fail!("#{path} has more than #{max} characters") if units(input) > max
          fail!("#{path} has U+0000 or a lone surrogate") if !input.valid_encoding? || input.include?("\u0000")
          input.dup
        end

        # The length in UTF-16 code units, as JavaScript counts it.
        def units(input)
          input.valid_encoding? ? input.encode("UTF-16LE").bytesize / 2 : input.length
        end

        def short(input, path) = text(input, path, LIMITS[:maxShort])

        def id(input, path)
          s = text(input, path, LIMITS[:maxId])
          fail!("#{path} must match #{ID_TEXT}") unless ID.match?(s)
          s
        end

        def ids(input, path)
          fail!("#{path} must be a list") unless input.is_a?(Array)
          fail!("#{path} must have 1 to #{LIMITS[:maxIds]} IDs") if input.empty? || input.size > LIMITS[:maxIds]
          input.each_with_index.map { |x, i| id(x, "#{path}[#{i}]") }
        end

        # A safe integer >= 0. A whole Float is an integer, as in JSON.
        def seq(input, path)
          ok = input.is_a?(Numeric) && !input.is_a?(Complex) && input.finite? && input == input.to_i
          fail!("#{path} must be an integer >= 0") unless ok && input >= 0 && input <= MAX_SAFE
          input.to_i
        end
      end
    end
  end
end
