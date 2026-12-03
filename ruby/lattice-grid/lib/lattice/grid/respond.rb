# frozen_string_literal: true

require "json"

module Lattice
  # The response helper and the Rails controller concern.
  module Grid
    ROUTING_KEYS = %w[controller action format].freeze

    module_function

    # The response for one request, for `render json:`. `params` is a JSON body (a String), a Hash,
    # or Rails params. Prefer the raw body: Rails params can add keys and can change `null` in arrays.
    # The response has `errors` when the request is bad; send it with status 400.
    def respond(scope, params, columns:, key: nil, max_body: 1_000_000)
      input = request_input(params, max_body)
      return input if input.is_a?(Hash) && input.key?(:errors)

      Query.new(scope, columns: columns, key: key).call(input)
    end

    def request_input(params, max_body)
      case params
      when String then json(params, max_body)
      when Hash then params
      else params.respond_to?(:to_unsafe_h) ? params.to_unsafe_h.except(*ROUTING_KEYS) : params
      end
    end

    def json(body, max_body)
      return error("too_long", "at most #{max_body} bytes") if body.bytesize > max_body

      text = body.dup.force_encoding(Encoding::UTF_8)
      return error("invalid", "must be JSON") unless text.valid_encoding?

      Json.parse(text)
    rescue JSON::NestingError
      error("too_deep", "JSON nesting is too deep")
    rescue JSON::ParserError, EncodingError
      error("invalid", "must be JSON")
    end

    def error(code, message)
      Query.errors([Issue.new(path: "", code: code, message: message)])
    end

    # Include in a Rails controller:
    #
    #   def rows
    #     render_lattice(Person.where(account: current_account), columns: COLUMNS, key: "id")
    #   end
    module Controller
      # Reads the raw JSON body, and renders the response, or the errors with status 400.
      def render_lattice(scope, columns:, key: nil, max_body: 1_000_000)
        body = Grid.respond(scope, request.raw_post, columns: columns, key: key, max_body: max_body)
        render json: body, status: body.key?(:errors) ? :bad_request : :ok
      end
    end
  end
end
