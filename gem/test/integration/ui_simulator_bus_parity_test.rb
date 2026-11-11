# frozen_string_literal: true

require_relative("../test_helper")
require_relative("../fixtures/test_facet")

module Interfacets
  # The same facet scenario must observe identical results whether the client code runs
  # inline in CRuby (:inline) or in mruby/WASM via Node (:nodo / :mruby_wasm). Inventory row K2.
  class UiSimulatorBusParityTest < InterfacetsTest
    Person = Interfacets::Test::Person
    TestFacet = Interfacets::Test::TestFacet

    def build_ui(type)
      @db = { "1" => Person.new("1", "name_value") }
      TestFacet.db = @db
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/person" => TestFacet }
      )
      Test::UiSimulator.new(
        bus: server_bus,
        router: router,
        type: type
      )
    end

    # Drives the scenario and returns everything observable as plain data.
    def observe(type)
      ui = build_ui(type)
      log = {}
      snap = lambda do |label|
        log[label] = {
          status: (
            ui
              .dom
              .one("span")
              .content
          ),
          name: (
            ui
              .dom
              .one("div")
              .content
          ),
          error: (
            ui
              .dom
              .all("#error-msg")
              .map(&:content)
          ),
          buttons: (
            ui
              .dom
              .all("button")
              .map(&:content)
          ),
          url: ui.url.url,
        }
      end

      ui.visit("/person/1")
      snap.("initial")

      ui
        .dom
        .one(
          "button",
          content: "empty_name"
        )
        .trigger("onClick")
      snap.("emptied")

      ui
        .dom
        .one("button", content: "revert")
        .trigger("onClick")
      snap.("reverted")

      ui
        .dom
        .one("div")
        .trigger("onClick")
      snap.("clicked")

      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      snap.("saved")
      log[:server_saved] = @db.fetch("1").saved

      ui.patch({ "name" => "patched" })
      snap.("patched")

      log
    end

    def test_inline_bus__matches_documented_behavior
      log = observe(:inline)

      assert_equal(
        { status: "clean", name: "name_value", error: [], buttons: %w[empty_name revert save],
          url: "root_url/person/1" },
        log["initial"],
      )
      assert_equal(
        "dirty",
        log["emptied"][:status]
      )
      assert_equal(
        ["can't be blank"],
        log["emptied"][:error]
      )
      assert_equal(
        "clean",
        log["reverted"][:status]
      )
      assert_equal(
        "name_value",
        log["reverted"][:name]
      )
      assert_equal(
        "clicked",
        log["clicked"][:name]
      )
      assert_equal("clean", log["saved"][:status])
      assert_equal(true, log[:server_saved])
      assert_equal(
        "patched",
        log["patched"][:name]
      )
    end

    def test_nodo_bus__observes_the_same_results_as_the_inline_bus
      assert_equal(
        observe(:inline),
        observe(:nodo)
      )
    end

    def test_mruby_wasm_type__is_served_by_the_nodo_bus
      ui = build_ui(:mruby_wasm)
      ui.visit("/person/1")

      assert_equal(

        "name_value",

        ui
          .dom
          .one("div")
          .content

      )
    end

    def test_inline_bus__exposes_the_same_handlers_as_nodo
      %i[inline nodo].each do |type|
        ui = build_ui(type)
        ui.visit("/person/1")

        assert_kind_of(
          Test::Js::Receivers::React::Node,
          ui.dom,
          type.to_s
        )
        assert_kind_of(
          Test::Js::Receivers::Timer,
          ui.timers,
          type.to_s
        )
        assert_kind_of(
          Test::Js::Receivers::Pubsub,
          ui.pubsub,
          type.to_s
        )
        assert_kind_of(
          Test::Js::Receivers::Url::Stream,
          ui.url,
          type.to_s
        )
      end
    end
  end
end
