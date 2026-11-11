# frozen_string_literal: true

require_relative("../test_helper")
require_relative(
  "../fixtures/invalidating_list_facet"
)

module Interfacets
  # `invalidates:` makes the server reload the parent/root before replying.
  class FacetInvalidationIntegrationTest < InterfacetsTest
    Entry = Interfacets::Test::InvalidatingEntry
    Db = Interfacets::Test::InvalidatingDb

    def build_simulator(facet)
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/lists" => facet }
      )
      Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
    end

    def entries(ui)
      ui
        .dom
        .all("div")
        .map(&:content)
    end

    def run_removal(facet)
      db = Db.new(
        [Entry.new("1", "one"), Entry.new("2", "two"), Entry.new("3", "three")]
      )
      facet.db = db
      ui = build_simulator(facet)
      ui.visit("/lists/1")
      assert_equal(
        ["entry: one", "entry: two", "entry: three"],
        entries(ui)
      )

      ui
        .dom
        .one(
          "button",
          content: "remove two"
        )
        .trigger("onClick")

      assert_equal(
        ["entry: one", "entry: three"],
        entries(ui)
      )
    end

    def test_invalidating__reloads_the_store_when_it_can
      run_removal(
        Interfacets::Test::InvalidatingListFacet
      )
    end

    def test_invalidating__uses_the_entitys_own_reload_hook
      run_removal(
        Interfacets::Test::HookedInvalidatingListFacet
      )
    end

    def nested_ui
      Interfacets::Test::NestedInvalidatingFacet.db =
        Db.new(
          [Entry.new("1", "one"), Entry.new("2", "two"), Entry.new("3", "three")]
        )
      ui = build_simulator(
        Interfacets::Test::NestedInvalidatingFacet
      )
      ui.visit("/lists/1")
      assert_equal(

        "total: 3",

        ui
          .dom
          .one("p")
          .content

      )
      ui
    end

    def test_invalidating_the_parent__reloads_only_the_parent
      ui = nested_ui
      ui
        .dom
        .one(
          "button",
          content: "parent two"
        )
        .trigger("onClick")

      assert_equal(
        ["entry: one", "entry: three"],
        entries(ui)
      )
      assert_equal(

        "total: 3",

        ui
          .dom
          .one("p")
          .content

      )
    end

    def test_invalidating_the_root__reloads_only_the_root
      ui = nested_ui
      ui
        .dom
        .one("button", content: "root two")
        .trigger("onClick")

      assert_equal(
        ["entry: one", "entry: two", "entry: three"],
        entries(ui)
      )
      assert_equal(

        "total: 2",

        ui
          .dom
          .one("p")
          .content

      )
    end

    def test_invalidating_parent_and_root__reloads_both
      ui = nested_ui
      ui
        .dom
        .one("button", content: "both two")
        .trigger("onClick")

      assert_equal(
        ["entry: one", "entry: three"],
        entries(ui)
      )
      assert_equal(

        "total: 2",

        ui
          .dom
          .one("p")
          .content

      )
    end

    def test_server__rejects_actions_the_server_does_not_declare
      Interfacets::Test::InvalidatingListFacet.db = Db.new([Entry.new("1", "one")])
      ui = build_simulator(
        Interfacets::Test::InvalidatingListFacet
      )
      ui.visit("/lists/1")
      api = ui.router.call("/lists/1")

      %w[nonexistent after_remove after_load].each do |action|
        event = {
          "id" => "x", "from" => "client", "to" => "server", "nesting" => ["root"],
          "action" => action, "payload" => { "attributes" => {} }
        }
        assert_raises(
          Shared::Entities::Bus::InvalidAction,
          action
        ) { api.handle(event) }
      end
    end
  end
end
