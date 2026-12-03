# frozen_string_literal: true

require "active_record"
require "active_record/connection_adapters/postgresql_adapter"

# The test databases. SQLite always runs. Postgres runs when LATTICE_PG=1 and the server answers.
# The Postgres database name always starts with lattice_test_ruby.
module Database
  PG_NAME = "lattice_test_ruby"
  PG = { adapter: "postgresql", host: ENV.fetch("PGHOST", "/tmp"),
         username: ENV.fetch("PGUSER", ENV.fetch("USER", nil)), database: PG_NAME }.freeze

  # The base class of the SQLite models.
  class SqliteRecord < ActiveRecord::Base
    self.abstract_class = true
    establish_connection(adapter: "sqlite3", database: ":memory:")
  end

  # The base class of the Postgres models.
  class PgRecord < ActiveRecord::Base
    self.abstract_class = true
  end

  module_function

  def models
    bases.map { |base| model(base, "people") }
  end

  def bases
    [SqliteRecord, (PgRecord if postgres?)].compact
  end

  # The model of a conformance dataset, with its table and rows.
  def model(base, dataset)
    @model ||= {}
    @model[[base, dataset]] ||= begin
      klass = Class.new(base) { self.table_name = dataset }
      const_set("#{base.name.split('::').last.delete_suffix('Record')}#{dataset.capitalize}", klass)
      create(klass, Conformance.dataset(dataset))
      klass
    end
  end

  def postgres?
    return @postgres if defined?(@postgres)

    @postgres = ENV["LATTICE_PG"] == "1" && create_pg_database
  end

  def create_pg_database
    admin = ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.new(PG.merge(database: "postgres"))
    admin.execute("DROP DATABASE IF EXISTS #{PG_NAME}")
    admin.execute("CREATE DATABASE #{PG_NAME}")
    admin.disconnect!
    PgRecord.establish_connection(PG)
    at_exit { drop_pg_database }
    true
  rescue StandardError => e
    warn "Postgres tests skipped: #{e.message.lines.first}"
    false
  end

  def drop_pg_database
    PgRecord.connection_pool.disconnect!
    admin = ActiveRecord::ConnectionAdapters::PostgreSQLAdapter.new(PG.merge(database: "postgres"))
    admin.execute("DROP DATABASE IF EXISTS #{PG_NAME}")
    admin.disconnect!
  end

  TYPES = { "string" => :string, "number" => :integer, "date" => :date, "boolean" => :boolean }.freeze

  def create(klass, dataset)
    klass.connection.create_table(klass.table_name, force: true) do |t|
      dataset.fetch("columns").each { |c| t.column(c["name"], TYPES.fetch(c["type"])) unless c["name"] == "id" }
      t.integer :tenant, default: 1
    end
    klass.insert_all!(dataset.fetch("rows"))
    klass.reset_column_information
  end

  def postgres_model?(klass)
    klass.connection.adapter_name.match?(/postg/i)
  end
end
