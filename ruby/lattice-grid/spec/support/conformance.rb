# frozen_string_literal: true

require "json"

# Reads the shared conformance suite in packages/protocol at the repo root.
module Conformance
  FILE = File.expand_path("../../../../packages/protocol/conformance/cases.v1.json", __dir__)

  module_function

  def suite
    @suite ||= Lattice::Grid::Json.parse(File.read(FILE))
  end

  def dataset(name = "people")
    suite.fetch("datasets").fetch(name)
  end

  def cases
    suite.fetch("cases")
  end
end
