# frozen_string_literal: true

require_relative "lib/lattice/grid/version"

Gem::Specification.new do |spec|
  spec.name = "lattice-grid"
  spec.version = Lattice::Grid::VERSION
  spec.authors = ["Joe Gaudet"]
  spec.email = ["joe@joegaudet.com"]

  spec.summary = "The Lattice grid wire protocol for Rails and ActiveRecord."
  spec.homepage = "https://joegaudet.com/ember-lattice/"
  spec.license = "MIT"
  spec.required_ruby_version = ">= 3.2"

  spec.metadata["source_code_uri"] = "https://github.com/joegaudet/ember-lattice/tree/main/ruby/lattice-grid"
  spec.metadata["bug_tracker_uri"] = "https://github.com/joegaudet/ember-lattice/issues"
  spec.metadata["rubygems_mfa_required"] = "true"

  spec.files = Dir["lib/**/*.rb", "LICENSE", "README.md"]
  spec.require_paths = ["lib"]

  spec.add_dependency "activerecord", ">= 7.1"
end
