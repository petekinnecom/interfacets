# frozen_string_literal: true

require_relative("../test_helper")
require_relative("support/bus_assertions")
require(
  "fixtures/client_system_facets"
)

module Interfacets
  # Inventory I3: behavior of the client System / Bus / Registry as observable
  # from a facet (state lifetime, bus isolation, channel lookup, bad events).
  class FacetClientSystemTest < InterfacetsTest
    include(BusAssertions)

    C = Test::ClientSystem

    def setup
      super
      C.db = {
        "1" => C::Rec.new("1", "one", nil),
        "2" => C::Rec.new("2", "two", nil),
      }
    end

    def simulator
      bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: bus,
        paths: { "/sys" => C::SysFacet }
      )
      Test::UiSimulator.new(bus: bus, router: router)
    end

    def click(ui, label)
      ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def test_client_state__persists_across_events_within_a_visit
      ui = simulator
      ui.visit("/sys/1")
      click(ui, "rename")
      click(ui, "note")
      assert_equal(

        "name=edited",

        ui
          .dom
          .one("p#name")
          .content

      )
      assert_equal(

        "note=n1",

        ui
          .dom
          .one("p#note")
          .content

      )
    end

    def test_visit__again_discards_unsaved_client_state
      ui = simulator
      ui.visit("/sys/1")
      click(ui, "rename")
      ui.visit("/sys/1")
      assert_equal(

        "name=one",

        ui
          .dom
          .one("p#name")
          .content

      )
    end

    def test_simulators__separate_ones_have_independent_client_state
      a = simulator
      b = simulator
      a.visit("/sys/1")
      b.visit("/sys/2")
      click(a, "rename")
      assert_equal(

        "name=edited",

        a
          .dom
          .one("p#name")
          .content

      )
      assert_equal(

        "name=two",

        b
          .dom
          .one("p#name")
          .content

      )
      # the "current bus" is switched per event, so b keeps working afterwards
      click(b, "note")
      assert_equal(

        "note=n1",

        b
          .dom
          .one("p#note")
          .content

      )
      assert_equal(

        "note=",

        a
          .dom
          .one("p#note")
          .content

      )
    end

    def test_event__to_unknown_channel_raises
      ui = simulator
      ui.visit("/sys/1")
      assert_raises(KeyError) do
        ui.dispatch("bogus", {})
      end
    end

    def test_channel__asking_for_one_that_is_not_loaded_raises
      ui = simulator
      ui.visit("/sys/1")
      click(ui, "audio") # loaded on both buses
      assert_bus_error(
        inline: [
          KeyError,
          'channel "nonesuch" is not registered; add it to the channels passed to initBus ' \
          "(registered: interfacets:api, dom, url, timer, audio, pubsub)",
        ],
      ) { click(ui, "nonesuch") }
    end

    def test_url_channel__is_reachable_by_its_type_name_alias
      ui = simulator
      ui.visit("/sys/1")
      click(ui, "url_alias")
      assert_equal(

        "name=two",

        ui
          .dom
          .one("p#name")
          .content

      )
    end

    def test_timer_channel__is_loaded_in_the_test_bus
      ui = simulator
      ui.visit("/sys/1")
      click(ui, "timer")
      ui
        .timers
        .first
        .notify
      assert_equal(

        "note=ticked",

        ui
          .dom
          .one("p#note")
          .content

      )
    end
  end
end
