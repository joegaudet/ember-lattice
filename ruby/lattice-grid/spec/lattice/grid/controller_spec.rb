# frozen_string_literal: true

require "json"

RSpec.describe Lattice::Grid::Controller do
  let(:controller_class) do
    Class.new do
      include Lattice::Grid::Controller

      attr_reader :rendered, :request

      def initialize(body)
        @request = Struct.new(:raw_post).new(body)
      end

      def render(**options)
        @rendered = options
      end
    end
  end
  let(:columns) { Conformance.dataset.fetch("columns") }

  def render(body)
    controller = controller_class.new(body)
    controller.render_lattice(Database.models.first.all, columns: columns, key: "id")
    controller.rendered
  end

  it "renders the response with status 200" do
    body = JSON.generate("v" => 1, "range" => { "start" => 0, "end" => 1 }, "sort" => [], "filter" => nil,
                         "group" => { "by" => [], "keys" => [] }, "aggregate" => [])
    expect(render(body)).to include(status: :ok, json: include(rows: [include("id" => 1)]))
  end

  it "renders the errors with status 400" do
    expect(render("{}")).to include(status: :bad_request, json: include(:errors))
  end
end
