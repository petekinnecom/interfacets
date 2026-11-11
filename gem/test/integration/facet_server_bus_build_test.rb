# frozen_string_literal: true

require_relative("../test_helper")
require(
  "fixtures/server_actions_facets"
)

# Server::Bus#build is a public helper: it wraps a store in a facet's server entity without going
# through a router.
module Interfacets
  class FacetServerBusBuildTest < InterfacetsTest
    Rec = Test::ServerActions::Rec
    ActionsFacet = Test::ServerActions::ActionsFacet

    def setup
      super
      @bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
    end

    def test_build__wraps_a_store_in_the_facets_server_entity
      api = @bus.build(
        name: ActionsFacet,
        store: Rec.new("1", "orig", "s", 0)
      )

      assert_equal(
        ActionsFacet.name,
        api.name.to_s
      )
      assert_equal("orig", api.entity.name)
    end

    def test_build__accepts_the_facet_name_as_a_string
      api = @bus.build(
        name: ActionsFacet.name,
        store: Rec.new("1", "orig", "s", 0)
      )

      assert_equal(
        ActionsFacet.name,
        api.name.to_s
      )
    end

    def test_build__wraps_a_hash_store
      api = @bus.build(

        name: ActionsFacet,
        store: { id: "1", name: "from-hash", secret: "s", count: 0 }

      )

      assert_equal("from-hash", api.entity.name)
    end

    def test_built_entity__renders_a_hydrate_reply
      api = @bus.build(
        name: ActionsFacet,
        store: Rec.new("1", "orig", "s", 0)
      )

      reply = api.render
      assert_equal(
        ActionsFacet.name,
        reply.fetch(:facet).to_s
      )
      assert_equal(
        "hydrate",
        reply.fetch(:payload).fetch(:action)
      )
    end
  end
end
