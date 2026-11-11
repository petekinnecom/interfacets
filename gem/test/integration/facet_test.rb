# frozen_string_literal: true

require_relative("../test_helper")

require("logger")
require("fixtures/facet_basics_facets")

module Interfacets
  class FacetTest < InterfacetsTest

    Person = Test::FacetBasics::Person
    TestFacet = Test::FacetBasics::TestFacet

    def setup
      super
      @db = { "1" => Person.new(id: "1", name: "name_value") }
      TestFacet.db = @db
    end

    def test_facet__data_flow
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/person" => TestFacet
        }
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      ui.visit("/person/1")
      name_div = (
        ui
          .dom
          .all("div")
          .first
      )
      assert_equal("name_value", name_div.content)
      name_div.trigger("onClick")
      assert_equal(

        "clicked",

        ui
          .dom
          .all("div")
          .first
          .content

      )

      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      assert(@db.fetch("1").saved)
      assert_equal(
        "root_url/person/1",
        ui.url.url
      )
    end

    def test_timer__callback
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
         "/person" => TestFacet
       }
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      ui.visit("/person/1")
      @db.fetch("1")

      assert_equal(

        "Timer not fired",

        ui
          .dom
          .all("div")
          .last
          .content

      )

      ui
        .dom
        .one(
          "button",
          content: "start_timer"
        )
        .trigger("onClick")

      assert_equal(

        1,

        ui
          .timers
          .registrations
          .size

      )
      assert_equal(

        1000.0,

        ui
          .timers
          .first
          .ms

      )

      # Manually trigger the timer to simulate the timeout firing
      ui
        .timers
        .first
        .notify

      assert_equal(

        "Timer fired!",

        ui
          .dom
          .all("div")
          .last
          .content

      )
    end

    def test_facet__inheritance
      assert(
        TestFacet.server_entity_class < TestFacet.entity_base_class
      )
      assert(
        TestFacet.entity_base_class < Shared::Entity
      )

      # Inherited from entity_base
      assert(

        TestFacet
          .server_entity_class
          .accessors
          .key?("id")

      )
      assert(

        TestFacet
          .server_entity_class
          .accessors
          .key?("name")

      )
      assert(

        TestFacet
          .server_entity_class
          .actions
          .key?("save")

      )

      # Local to server_entity or explicitly set in server_entity_class
      assert_equal(
        "server",
        TestFacet.server_entity_class.entity_role
      )
    end

    def test_patch__data_flow
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/person" => TestFacet
        }
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      ui.visit("/person/1")
      name_div = (
        ui
          .dom
          .all("div")
          .first
      )
      assert_equal("name_value", name_div.content)

      ui.patch({ "name" => "patched_name" })

      assert_equal(

        "patched_name",

        ui
          .dom
          .all("div")
          .first
          .content

      )
    end
  end
end
