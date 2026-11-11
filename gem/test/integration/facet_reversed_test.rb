# frozen_string_literal: true

require_relative("../test_helper")
require("fixtures/reversed_facets")

module Interfacets
  class FacetReversedTest < InterfacetsTest
    R = Test::Reversed


    def setup
      super
      @db = {
        "1" => R::User.new(
          "1",
          "Alice",
          "alice@example.com",
          false,
          R::Profile.new("Initial Bio")
        )
      }
      R.db = @db
    end

    def test_reversed_dsl__order_still_works
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/user" => R::ReverseTestFacet
        }
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      ui.visit("/user/1")

      assert_equal(

        "Alice",

        ui
          .dom
          .one("#user-name")
          .content

      )
      assert_equal(

        "Initial Bio",

        ui
          .dom
          .one("#user-bio")
          .content

      )

      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      assert(@db.fetch("1").saved)

      ui
        .dom
        .one(
          "button",
          content: "update_bio"
        )
        .trigger("onClick")
      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      assert_equal(

        "New Bio",

        ui
          .dom
          .one("#user-bio")
          .content

      )
      assert_equal(

        "New Bio",

        @db
          .fetch("1")
          .profile
          .bio

      )

      user = @db.fetch("1")
      user.email = "invalid-email"
      user.saved = false

      ui.visit("/user/1")
      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")

      # Should NOT be saved because of validation
      refute(@db.fetch("1").saved)

      assert_equal(

        "must be valid",

        ui
          .dom
          .one("#email-error")
          .content

      )
    end

    def test_inheritance__reversed_definition_order
      # This confirms that even if defined last, the inheritance is set up correctly
      assert(
        R::ReverseTestFacet.server_entity_class < R::ReverseTestFacet.entity_base_class
      )
      assert(
        R::ReverseTestFacet.entity_base_class < Shared::Entity
      )

      assert(

        R::ReverseTestFacet
          .server_entity_class
          .accessors
          .key?("name")

      )
      assert(

        R::ReverseTestFacet
          .server_entity_class
          .actions
          .key?("save")

      )
      assert(

        R::ReverseTestFacet
          .server_entity_class
          .associations
          .key?("profile")

      )
    end
  end
end
