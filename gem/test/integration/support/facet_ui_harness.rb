# frozen_string_literal: true

require_relative("../../test_helper")
require("fixtures/thing_facets")

module Interfacets
  # Shared plumbing for facet tests that only care about a single dom view.
  #
  # `build_ui(SomeThingFacet)` routes /things/:id to a fixture facet (one that includes
  # Test::ThingFacet) and returns a Test::UiSimulator already visiting /things/1. The facet must be
  # a named constant in a file under test/fixtures, because under NODO=1 the client runs in mruby
  # and loads the facet from that file by name. The simulator uses the bus type for the current run
  # (inline, or the mruby/Nodo bus under NODO=1) unless `type:` is given.
  module FacetUiHarness
    FIXTURES = File.expand_path("../../fixtures", __dir__)

    def build_ui(facet, thing: Test::Things.thing, type: nil, contract_path: nil,
      validation: :strict, visit: true)
      @thing = thing
      Test::Things.db = { thing.id => thing }
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [FIXTURES]
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/things" => facet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,

        router: router,

        type: type,
        contract_path: contract_path,

        validation: validation
      )
      ui.visit("/things/#{thing.id}") if visit
      ui
    end
  end
end
