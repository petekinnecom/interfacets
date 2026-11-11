# frozen_string_literal: true

require_relative("../test_helper")

require("logger")
require("fixtures/mount_facets")

module Interfacets
  class FacetArrayMountTest < InterfacetsTest

    M = Test::Mount

    def setup
      super
      M.grandchild_data = M::Grandchild.new(id: 42, name: "Antigravity")
    end

    def test_array_mount__nested_data_flow
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/parent" => M::ArrayParentFacet
        }
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      ui.visit("/parent")

      parent_container = ui.dom.one(".parent-container")
      assert(parent_container)

      grandchild_name = parent_container.one(".grandchild-name")
      assert(grandchild_name)
      assert_equal(
        "Sir/Madam Antigravity",
        grandchild_name.content
      )
    end
  end
end
