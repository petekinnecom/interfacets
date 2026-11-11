# frozen_string_literal: true

require_relative("../test_helper")
require("fixtures/navigation_facets")

module Interfacets
  class FacetNavigationIntegrationTest < InterfacetsTest
    N = Test::Navigation

    def build_simulator
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "root_url/items" => N::ItemIndexFacet,
          "root_url/item" => N::ItemShowFacet,
        },
      )

      Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )
    end

    def test_facet_navigation__in_place_via_url_channel
      ui = build_simulator

      ui.visit("root_url/items")
      assert_equal(
        ["Item Index"],
        ui
          .dom
          .all("h1")
          .map(&:content)
      )

      # Click button to navigate to /items/42 via channel(:url).render
      ui
        .dom
        .one(
          "button",
          content: "View Item 42 via url.render"
        )
        .trigger("onClick")
      assert_equal(
        ["Item 42: Widget 42"],
        ui
          .dom
          .all("h1")
          .map(&:content)
      )

      # Click button to navigate back to /items via channel(:url).render
      ui
        .dom
        .one(
          "button",
          content: "Back to Index"
        )
        .trigger("onClick")
      assert_equal(
        ["Item Index"],
        ui
          .dom
          .all("h1")
          .map(&:content)
      )

      # Click button to navigate to /items/42 via channel(:url).navigate
      ui
        .dom
        .one(
          "button",
          content: "View Item 42 via url.navigate"
        )
        .trigger("onClick")
      assert_equal(
        ["Item 42: Widget 42"],
        ui
          .dom
          .all("h1")
          .map(&:content)
      )
    end

    def test_api_channel__does_not_support_render
      api_builder = Client::Channels::Api::Builder.new
      refute_respond_to(api_builder, :render)
      assert_raises(NoMethodError) do
        api_builder.render("/items")
      end
    end
  end
end
