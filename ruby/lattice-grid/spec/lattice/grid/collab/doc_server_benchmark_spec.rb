# frozen_string_literal: true

# The submit cost on a 10,000-cell doc (ADR 0020). The target is 50 ms; the bound here is wider,
# so a slow CI runner does not fail it. The spec prints the median.
RSpec.describe Lattice::Grid::Collab::DocServer do
  include CollabHelpers

  # 1,000 rows of 9 numbers and one range formula.
  def big_doc
    rows = (1..1000).map { |r| "r#{r}" }
    cols = (1..10).map { |c| "c#{c}" }
    cells = rows.flat_map do |r|
      cols[0..-2].map { |c| at(r, c).merge("value" => 1) } +
        [at(r, cols.last).merge("formula" => "=SUM({{c1,#{r}:c9,#{r}}})")]
    end
    { "sheets" => [{ "id" => "s1", "name" => "Sheet1", "rows" => rows, "cols" => cols, "cells" => cells }] }
  end

  # Submits 11 edits and gives the median time of the last 10 in ms. The first one warms up.
  def median_submit_ms(client)
    times = (1..11).map do |i|
      started = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      client.submit([set("r#{i}", "c1", i + 1)], i - 1)
      Process.clock_gettime(Process::CLOCK_MONOTONIC) - started
    end
    median = times.drop(1).sort[5] * 1000
    RSpec.configuration.reporter.message(format("collab submit, 10,000 cells (Ruby): %.1f ms (median of 10)", median))
    median
  end

  let(:client) { CollabTestClient.new(server.tap { |s| s.create("d1", big_doc) }, "a").join }

  it "applies one submit on a 10,000-cell doc in less than 250 ms", :aggregate_failures do
    expect(median_submit_ms(client)).to be < 250
    sum = { "sheet" => "s1", "row" => "r11", "col" => "c10", "value" => 20 }
    expect(client.inbox.last).to include("type" => "ops", "seq" => 11, "changes" => include(sum))
  end
end
