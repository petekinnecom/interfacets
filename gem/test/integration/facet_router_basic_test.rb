# frozen_string_literal: true

require_relative("../test_helper")
require("fixtures/router_basic_facets")

# Characterization tests for BasicRouter, Server::Bus and server registry
# behavior (inventory rows D9, D10, D11, H3).
module Interfacets
  class FacetRouterBasicTest < InterfacetsTest
    R = Test::RouterBasic

    def setup
      super
      R.calls = []
      @bus = Server::Bus.new(

        root_url: "http://host",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
    end

    def ui_for(**router_opts)
      router = Server::BasicRouter.new(bus: @bus, **router_opts)
      Test::UiSimulator.new(bus: @bus, router:)
    end

    def test_router__exact_path_routes_with_nil_id
      ui = ui_for(
        paths: { "/pages" => R::PageFacet }
      )
      ui.visit("/pages")
      assert_equal(

        "page id=nil",

        ui
          .dom
          .one("h1")
          .content

      )
      assert_equal([[nil, {}]], R.calls)
      assert_equal(
        "http://host/pages",
        ui.url.url
      )
    end

    def test_router__trailing_segment_is_the_id
      ui = ui_for(
        paths: { "/pages" => R::PageFacet }
      )
      ui.visit("/pages/42")
      assert_equal(

        "page id=\"42\"",

        ui
          .dom
          .one("h1")
          .content

      )
      assert_equal([["42", {}]], R.calls)
      assert_equal(
        "http://host/pages/42",
        ui.url.url
      )
    end

    def test_router__root_url_prefix_is_stripped_before_routing
      ui = ui_for(
        paths: { "/pages" => R::PageFacet }
      )
      ui.visit("http://host/pages/7")
      assert_equal(

        "page id=\"7\"",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_router__leading_slash_is_optional
      ui = ui_for(
        paths: { "/pages" => R::PageFacet }
      )
      ui.visit("pages/7")
      assert_equal(

        "page id=\"7\"",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_router__paths_may_be_declared_without_leading_slash
      ui = ui_for(
        paths: { "pages" => R::PageFacet }
      )
      ui.visit("/pages/7")
      assert_equal(

        "page id=\"7\"",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_router__paths_may_name_facet_by_constant_string
      ui = ui_for(
        paths: { "/pages" => "Interfacets::Test::RouterBasic::PageFacet" }
      )
      ui.visit("/pages/7")
      assert_equal(

        "page id=\"7\"",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_router__multiple_paths_route_to_their_own_facet
      ui = ui_for(
        paths: { "/pages" => R::PageFacet, "/others" => R::OtherFacet }
      )
      ui.visit("/others/3")
      assert_equal(

        "other id=\"3\"",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_router__unhandled_route_raises
      ui = ui_for(
        paths: { "/pages" => R::PageFacet }
      )
      error = assert_raises(Server::BasicRouter::NotFound) { ui.visit("/nope/1") }
      assert_equal(
        "unhandled route: /nope/1",
        error.message
      )
    end

    def test_router__only_one_trailing_segment_is_treated_as_id
      ui = ui_for(
        paths: { "/pages" => R::PageFacet }
      )
      error = assert_raises(Server::BasicRouter::NotFound) { ui.visit("/pages/1/2") }
      assert_equal(
        "unhandled route: /pages/1/2",
        error.message
      )
    end

    def test_default_route__handles_unmatched_paths
      ui = ui_for(
        paths: { "/pages" => R::PageFacet, "/home" => R::OtherFacet },
        default: "/home"
      )
      ui.visit("/totally/unknown")
      assert_equal(

        "other id=nil",

        ui
          .dom
          .one("h1")
          .content

      )
      # the default's own path is what the facet reports
      assert_equal("http://host/home", ui.url.url)
    end

    def test_default_route__does_not_shadow_matching_routes
      ui = ui_for(
        paths: { "/pages" => R::PageFacet, "/home" => R::OtherFacet },
        default: "/home"
      )
      ui.visit("/pages/5")
      assert_equal(

        "page id=\"5\"",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    # A nil url with a default route resolves to the default.
    def test_default_route__nil_url_falls_to_default
      router = Server::BasicRouter.new(

        bus: @bus,

        paths: { "/home" => R::OtherFacet },
        default: "/home"

      )
      api = router.call(nil)
      assert_equal("/home", api.entity.api_path)
    end

    def test_bus_client_system_json__includes_root_url
      json = JSON.parse(
        @bus.client_system_json(only_facets: true).to_json
      )
      assert_equal(
        "http://host",
        json.fetch("root_url")
      )
      assert(json.key?("assets"))
    end
  end
end
