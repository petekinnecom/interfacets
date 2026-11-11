# frozen_string_literal: true

require_relative("../test_helper")
require(
  "fixtures/facet_template_integration_facets"
)

module Interfacets
  class FacetTemplateIntegrationTest < InterfacetsTest
    def test_facet_as_template__rendering
      server_bus = Server::Bus.new(
        root_url: "http://test.host",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/test" => Test::FacetTemplateIntegration::PageFacet
        }
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      ui.visit("/test/1")
      page = ui.dom.one("div.page")
      card = page.one("div.card")

      header = card.one("div.card-header")
      assert_equal(
        "Title: Alice",
        header.one("h1").content
      )

      body = card.one("div.card-body")
      assert_equal(
        "Main Content",
        body.one("p").content
      )

      footer = card.one("div.card-footer")
      assert(
        footer.one(
          "button",
          content: "Footer Action"
        )
      )
    end
  end
end
