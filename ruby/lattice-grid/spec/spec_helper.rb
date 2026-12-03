# frozen_string_literal: true

require "lattice/grid"

# The collab specs run the IronCalc module that `cargo build` makes in wasm/ironcalc-wasi (ADR 0020).
ENV["LATTICE_IRONCALC_WASM"] ||= File.expand_path(
  "../../../wasm/ironcalc-wasi/target/wasm32-wasip1/release/ironcalc_wasi.wasm", __dir__
)
require_relative "support/conformance"
require_relative "support/database"
require_relative "support/compare"
require_relative "support/parse_fixtures"
require_relative "support/parse_rejects"
require_relative "support/random_json"
require_relative "support/collab"

RSpec.configure do |config|
  config.disable_monkey_patching!
  config.expect_with(:rspec) { |c| c.syntax = :expect }
end
