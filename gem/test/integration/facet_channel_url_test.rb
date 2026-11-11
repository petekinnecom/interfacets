# frozen_string_literal: true

require_relative("../test_helper")
require("fixtures/channel_url_facets")

# Characterization tests for the URL channel and server-side facet switching
# (inventory rows D5, H7, H8, I3).
module Interfacets
  class FacetChannelUrlTest < InterfacetsTest
    def ui
      @ui ||= (
        begin
        bus = Server::Bus.new(

          root_url: "http://host",
          asset_paths: [File.expand_path("../fixtures", __dir__)]

        )
        router = Server::BasicRouter.new(
          bus:,
          paths: { "/u" => Test::ChannelUrl::UrlFacet }
        )
        Test::UiSimulator.new(bus:, router:)
      end
      )
    end

    def test_url__default_is_root_url_plus_api_path
      ui.visit("/u/plain")
      assert_equal(
        "http://host/u/plain",
        ui.url.url
      )
    end

    def test_url__path_with_query_params
      ui.visit("/u/query")
      assert_equal(
        "http://host/search?q=a+b&page=2",
        ui.url.url
      )
    end

    def test_url__empty_query_params_are_omitted
      ui.visit("/u/empty_query")
      assert_equal(
        "http://host/search",
        ui.url.url
      )
    end

    def test_url__relative_and_absolute_paths_are_joined_to_root_url
      ui.visit("/u/absolute")
      assert_equal(
        "http://host/abs/path",
        ui.url.url
      )
    end

    def test_url__updates_after_client_side_change
      ui.visit("/u/plain")
      ui
        .dom
        .one("button", content: "to_query")
        .trigger("onClick")
      assert_equal(
        "http://host/search?q=a+b&page=2",
        ui.url.url
      )
    end

    def test_redirect__is_readable_through_simulator
      ui.visit("/u/redirect")
      assert_equal(
        { "url" => "/elsewhere", "query" => { "x" => 1 } },
        ui.url.redirected_url
      )
      assert_nil(ui.url.url)
    end
  end
end
