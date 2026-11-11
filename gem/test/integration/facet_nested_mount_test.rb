# frozen_string_literal: true

require_relative("../test_helper")

require("logger")
require("fixtures/mount_facets")

module Interfacets
  class FacetNestedMountTest < InterfacetsTest

    M = Test::Mount

    def test_nested_mount__data_flow
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/person" => M::PersonShowFacet
        }
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      ui.visit("/person/123")

      layout_container = ui.dom.one(".layout-container")
      assert(layout_container)

      name_div = layout_container.one(".person-name")
      assert_equal("pete 123", name_div.content)
    end
  end
end
