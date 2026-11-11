# frozen_string_literal: true

require_relative("../test_helper")
require_relative(
  "../fixtures/pubsub_page_facet"
)

module Interfacets
  class FacetPubsubIntegrationTest < InterfacetsTest
    ItemRecord = Interfacets::Test::PubsubItemRecord
    PageRecord = Interfacets::Test::PubsubPageRecord
    PageFacet = Interfacets::Test::PubsubPageFacet

    def setup
      super
      @record = PageRecord.new(
        "1",
        "debug/backups",
        "Backups Page",
        "42",
        [
          ItemRecord.new(
            "10",
            "Daily Backup",
            "running"
          ),
        ],
      )
      PageFacet.db = { "1" => @record }
    end

    def build_simulator
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/pages" => PageFacet,
        },
      )

      Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )
    end

    def test_pubsub__declarations_and_nested_facet_bubbling
      ui = build_simulator
      ui.visit("/pages/1")

      assert_equal(
        [
          "hub:page:debug/backups",
          "global:announcements",
          "extra:debug/backups",
          "backup_run:42",
        ],
        ui.pubsub.topics,
      )
      assert(
        ui.pubsub.listening?("hub:page:debug/backups")
      )
      assert(
        ui.pubsub.listening?("backup_run:42")
      )
      refute(
        ui.pubsub.listening?("backup_run:99")
      )

      # Dynamically change child facet state -> topic updates on re-render
      ui
        .dom
        .one(
          "button",
          content: "Switch Run"
        )
        .trigger("onClick")
      assert(
        ui.pubsub.listening?("backup_run:99")
      )
      refute(
        ui.pubsub.listening?("backup_run:42")
      )

      # Clear child run -> child topic unsubscribes on re-render
      ui
        .dom
        .one("button", content: "Clear Run")
        .trigger("onClick")
      refute(
        ui.pubsub.listening?("backup_run:99")
      )
      assert_equal(
        [
          "hub:page:debug/backups",
          "global:announcements",
          "extra:debug/backups",
        ],
        ui.pubsub.topics,
      )
    end

    def test_signal_triggered_refresh__updates_server_data_while_preserving_drafts_and_dirty_fields
      ui = build_simulator
      ui.visit("/pages/1")

      assert_equal(

        "Backups Page",

        ui
          .dom
          .one("h1")
          .content

      )
      assert_includes(

        ui
          .dom
          .all("div")
          .map(&:content),

        "Daily Backup:running"

      )

      # User makes local dirty edit to protected field and adds an unpersisted draft item
      ui
        .dom
        .one(
          "button",
          content: "Edit Title Locally"
        )
        .trigger("onClick")
      ui
        .dom
        .one(
          "button",
          content: "Add Draft Item"
        )
        .trigger("onClick")

      assert_equal(

        "Local Dirty Title",

        ui
          .dom
          .one("h1")
          .content

      )
      assert_includes(

        ui
          .dom
          .all("div")
          .map(&:content),

        "Draft Item:draft"

      )

      # Background job updates server DB record
      @record.title = "Server Overwritten Title"
      @record
        .items
        .first
        .status = "completed"
      @record.items << ItemRecord.new(
        "11",
        "Weekly Backup",
        "queued"
      )

      # Notify an unsubscribed topic -> ignored (returns false)
      refute(
        ui.pubsub.notify(
          "hub:page:other",
          { "action" => "refresh" }
        )
      )
      assert_includes(

        ui
          .dom
          .all("div")
          .map(&:content),

        "Daily Backup:running"

      )

      # Notify subscribed topic -> triggers read-only refresh from server and merges as patch
      assert(
        ui.pubsub.notify(
          "hub:page:debug/backups",
          { "action" => "refresh" }
        )
      )

      div_contents = (
        ui
          .dom
          .all("div")
          .map(&:content)
      )
      # Server updates applied
      assert_includes(
        div_contents,
        "Daily Backup:completed"
      )
      assert_includes(
        div_contents,
        "Weekly Backup:queued"
      )
      # Unpersisted draft item preserved!
      assert_includes(
        div_contents,
        "Draft Item:draft"
      )
      # Dirty protected field preserved!
      assert_equal(

        "Local Dirty Title",

        ui
          .dom
          .one("h1")
          .content

      )
    end
  end
end
