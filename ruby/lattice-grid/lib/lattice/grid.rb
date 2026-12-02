# frozen_string_literal: true

require "active_record"
require_relative "grid/version"
require_relative "grid/limits"
require_relative "grid/kind"
require_relative "grid/dates"
require_relative "grid/json"
require_relative "grid/values"
require_relative "grid/parser"
require_relative "grid/request"
require_relative "grid/sql"
require_relative "grid/filter_sql"
require_relative "grid/keyset"
require_relative "grid/cells"
require_relative "grid/context"
require_relative "grid/tree_sql"
require_relative "grid/pivot_sql"
require_relative "grid/aggregate_sql"
require_relative "grid/pager"
require_relative "grid/levels"
require_relative "grid/query"
require_relative "grid/respond"

module Lattice
  # The Lattice grid wire protocol, version 1, for ActiveRecord.
  module Grid
  end
end
