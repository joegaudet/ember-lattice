# frozen_string_literal: true

require "lattice/grid"
require_relative "support/conformance"
require_relative "support/database"
require_relative "support/compare"
require_relative "support/parse_fixtures"
require_relative "support/parse_rejects"
require_relative "support/random_json"

RSpec.configure do |config|
  config.disable_monkey_patching!
  config.expect_with(:rspec) { |c| c.syntax = :expect }
end
