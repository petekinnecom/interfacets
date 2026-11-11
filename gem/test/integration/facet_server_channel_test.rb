# frozen_string_literal: true

require_relative("../test_helper")
require(
  "fixtures/server_channel_facets"
)

# Characterization tests for server-side channel usage from a server action
# (switching the rendered facet), Hash stores, and contract validation modes
# (inventory rows D4, H3, H7).
module Interfacets
  class FacetServerChannelTest < InterfacetsTest
    def ui
      @ui ||= (
        begin
        bus = Server::Bus.new(

          root_url: "http://host",
          asset_paths: [File.expand_path("../fixtures", __dir__)]

        )
        router = Server::BasicRouter.new(

          bus:,
          paths: { "/start" => Test::ServerChannel::StartFacet }

        )
        Test::UiSimulator.new(bus:, router:)
      end
      )
    end

    def test_hash_store__is_wrapped_and_rendered
      ui.visit("/start/1")
      assert_equal(

        "start t-1",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_server_action__without_channel_render_responds_with_after_action_and_state
      ui.visit("/start/1")
      ui
        .dom
        .one("button", content: "stay")
        .trigger("onClick")
      assert_equal(

        "start stayed",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_server_action__can_render_a_different_facet
      ui.visit("/start/1")
      ui
        .dom
        .one("button", content: "go")
        .trigger("onClick")
      assert_equal(

        "result: found t-1",

        ui
          .dom
          .one("h2")
          .content

      )
      assert_empty(ui.dom.all("h1"))
    end
  end
end
