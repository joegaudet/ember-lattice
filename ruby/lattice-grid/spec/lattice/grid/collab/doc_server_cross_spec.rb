# frozen_string_literal: true

# The cross-implementation check: the Ruby server gives the same outputs as the Node server for
# the client message sequences in spec/fixtures/collab/collab.json. Make the fixture again with
# spec/fixtures/collab/generate.mjs after a change to the Node server.
RSpec.describe Lattice::Grid::Collab::DocServer do
  context "with the Node fixture" do
    CollabFixture.data["scenarios"].each do |scenario|
      context "when it replays: #{scenario['name']}" do
        subject(:got) { CollabFixture.run(scenario) }

        scenario["inboxes"].each do |client, inbox|
          it "sends the Node messages to client #{client}" do
            expect(got["inboxes"].fetch(client, [])).to eq(CollabFixture.normal(inbox))
          end
        end

        %w[snapshot history docAt].each do |key|
          it("gives the Node #{key}") { expect(got[key]).to eq(CollabFixture.normal(scenario[key])) }
        end
      end
    end
  end
end
