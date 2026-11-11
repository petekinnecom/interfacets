# frozen_string_literal: true

require_relative("../test_helper")
require_relative(
  "../fixtures/refresh_board_facet"
)

module Interfacets
  # Server-pushed state (refresh signals and direct patches) merging into a
  # live client, driven entirely through the simulated browser.
  class FacetRefreshIntegrationTest < InterfacetsTest
    Item = Interfacets::Test::BoardItemRecord
    Owner = Interfacets::Test::BoardOwnerRecord
    Board = Interfacets::Test::BoardRecord
    BoardFacet = Interfacets::Test::RefreshBoardFacet

    def setup
      super
      @record = Board.new(
        "1",
        "Server Title",
        "Server Note",
        Owner.new("Ada", "ada@example.com"),
        [Item.new("10", "First", "running"), Item.new("11", "Second", "queued")],
      )
      BoardFacet.db = { "1" => @record }
      @ui = build_simulator
      @ui.visit("/boards/1")
    end

    def build_simulator
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/boards" => BoardFacet }
      )
      Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def refresh!
      assert(
        @ui.pubsub.notify(
          "board:1",
          { "action" => "refresh" }
        )
      )
    end

    def divs
      @ui
        .dom
        .all("div")
        .map(&:content)
    end

    # the reply to `refresh` is a `refresh` event with in_reply_to (merged
    # as a patch); it runs after(:refresh) on the entity that asked. A pushed
    # `patch` has no request, so it runs no hooks.
    def test_refresh_reply__runs_after_hooks_on_the_requesting_entity_only
      refresh!
      assert_equal(

        "refreshes=1",

        @ui
          .dom
          .one("em")
          .content

      )
      assert_equal(

        "owner_refreshes=0",

        @ui
          .dom
          .one("small")
          .content

      )

      click("Refresh Owner")
      assert_equal(

        "refreshes=1",

        @ui
          .dom
          .one("em")
          .content

      )
      assert_equal(

        "owner_refreshes=1",

        @ui
          .dom
          .one("small")
          .content

      )
    end

    def test_pushed_patch__runs_no_after_hooks
      @ui.pubsub.notify(

        "board:1",
        { "attributes" => { "title" => "Pushed" }, "nesting" => ["root"] }

      )
      assert_equal(

        "Pushed",

        @ui
          .dom
          .one("h1")
          .content

      )
      assert_equal(

        "refreshes=0",

        @ui
          .dom
          .one("em")
          .content

      )
    end

    def test_refresh__applies_server_changes_to_clean_fields
      @record.title = "New Server Title"
      @record.note = "New Server Note"
      @record.owner.email = "new@example.com"
      @record
        .items
        .first
        .status = "done"

      refresh!

      assert_equal(

        "New Server Title",

        @ui
          .dom
          .one("h1")
          .content

      )
      assert_equal(

        "New Server Note",

        @ui
          .dom
          .one("p")
          .content

      )
      assert_includes(

        @ui
          .dom
          .all("span")
          .map(&:content),

        "Owner: Ada (new@example.com)"

      )
      assert_includes(divs, "First:done")
    end

    def test_refresh__preserves_protected_dirty_fields_only
      click("Edit Title")
      click("Edit Note")
      @record.title = "New Server Title"
      @record.note = "New Server Note"

      refresh!

      # title is protected_during_patch and dirty: kept
      assert_equal(

        "Local Title",

        @ui
          .dom
          .one("h1")
          .content

      )
      # note is not protected: the server wins
      assert_equal(

        "New Server Note",

        @ui
          .dom
          .one("p")
          .content

      )
    end

    def test_refresh__does_not_clear_dirty_state_so_protection_survives_repeated_refreshes
      click("Edit Title")
      @record.title = "Server 2"
      refresh!
      @record.title = "Server 3"
      refresh!

      assert_equal(

        "Local Title",

        @ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_saving__clears_dirty_state_so_later_refreshes_apply
      click("Edit Title")
      click("Save")
      # the server persisted the client's title (it is the record), then
      # something else changes it
      assert_equal("Local Title", @record.title)
      @record.title = "Changed Elsewhere"

      refresh!

      assert_equal(

        "Changed Elsewhere",

        @ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_refresh__preserves_dirty_protected_field_of_mounted_reference
      click("Edit Owner Name")
      @record.owner.name = "Server Owner"
      @record.owner.email = "server@example.com"

      refresh!

      assert_includes(

        @ui
          .dom
          .all("span")
          .map(&:content),

        "Owner: Local Owner (server@example.com)"

      )
    end

    def test_mounted_facet__can_refresh_just_itself
      click("Edit Owner Name")
      @record.owner.name = "Server Owner"
      @record.owner.email = "server@example.com"
      @record.title = "New Server Title"

      click("Refresh Owner")

      assert_includes(

        @ui
          .dom
          .all("span")
          .map(&:content),

        "Owner: Local Owner (server@example.com)"

      )
      # the root was not part of the refresh
      assert_equal(

        "Server Title",

        @ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_refresh__preserves_dirty_protected_field_of_collection_item
      click("Edit First Item")
      @record
        .items
        .first
        .title = "Server First"
      @record
        .items
        .first
        .status = "done"
      @record
        .items
        .last
        .title = "Server Second"

      refresh!

      assert_includes(divs, "Local Item:done")
      assert_includes(divs, "Server Second:queued")
    end

    def test_refresh__adds_removes_and_keeps_drafts_in_place
      click("Add Draft Item")
      assert_equal(
        ["First:running", "Second:queued", "Draft:draft"],
        divs
      )

      @record.items.shift # removed on the server
      @record.items << Item.new("12", "Third", "new")

      refresh!

      assert_equal(
        ["Second:queued", "Draft:draft", "Third:new"],
        divs
      )
    end

    def test_refresh__keeps_draft_at_its_relative_position
      click("Add Draft Item")
      @record.items.unshift(Item.new("9", "Zeroth", "new"))

      refresh!

      assert_equal(
        ["Zeroth:new", "First:running", "Second:queued", "Draft:draft"],
        divs
      )
    end

    def test_refresh__keeps_a_leading_draft_first
      click("Add Draft First")
      assert_equal(
        ["Draft:draft", "First:running", "Second:queued"],
        divs
      )
      @record
        .items
        .first
        .status = "done"

      refresh!

      assert_equal(
        ["Draft:draft", "First:done", "Second:queued"],
        divs
      )
    end

    def test_custom_patch_merge_rule__applies_to_refresh_and_direct_patches
      click("Lock Note")
      @record.note = "New Server Note"

      refresh!
      assert_equal(

        "Server Note",

        @ui
          .dom
          .one("p")
          .content

      )

      @ui.patch({ "note" => "Pushed Note" })
      assert_equal(

        "Server Note",

        @ui
          .dom
          .one("p")
          .content

      )
    end

    def test_refresh_signal__other_topics_are_ignored
      @record.title = "New Server Title"
      refute(
        @ui.pubsub.notify(
          "board:other",
          { "action" => "refresh" }
        )
      )
      assert_equal(

        "Server Title",

        @ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_direct_patch__updates_clean_fields_and_respects_dirty_protected_ones
      click("Edit Title")

      @ui.patch(
        { "title" => "Pushed Title", "note" => "Pushed Note" }
      )

      assert_equal(

        "Local Title",

        @ui
          .dom
          .one("h1")
          .content

      )
      assert_equal(

        "Pushed Note",

        @ui
          .dom
          .one("p")
          .content

      )
    end

    def test_direct_patch__does_not_clear_dirty_state
      click("Edit Title")
      @ui.patch({ "note" => "Pushed Note" })
      @ui.patch({ "title" => "Pushed Title" })

      assert_equal(

        "Local Title",

        @ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_nested_patch__targets_only_the_nested_entity
      click("Edit Owner Name")

      @ui.patch(
        { "name" => "Pushed Owner", "email" => "pushed@example.com" },
        nesting: ["root", ["owner", nil]],
      )

      # the dirty protected name is kept; the clean email is applied
      assert_includes(

        @ui
          .dom
          .all("span")
          .map(&:content),

        "Owner: Local Owner (pushed@example.com)"

      )
      # root attributes are untouched
      assert_equal(

        "Server Title",

        @ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_patch__can_target_a_collection_item_by_id
      @ui.patch(

        { "status" => "completed", "title" => "Second Done" },
        nesting: ["root", ["items", "11"]]

      )

      assert_equal(
        ["First:running", "Second Done:completed"],
        divs
      )
    end

    def test_patch_envelope_broadcast__is_applied_by_pubsub
      api = Server::Registry.new.build(BoardFacet, @record)
      broadcast = JSON.parse(
        api.patch(
          attributes: { "note" => "Broadcast Note" }
        ).to_json
      )

      assert(
        @ui.pubsub.notify("board:1", broadcast)
      )

      assert_equal(

        "Broadcast Note",

        @ui
          .dom
          .one("p")
          .content

      )
    end

    def test_attributes_broadcast__is_applied_by_pubsub
      click("Edit Title")

      assert(

        @ui.pubsub.notify(
          "board:1",
          { "attributes" => { "title" => "Pushed", "note" => "Pushed Note" } },
        )

      )

      assert_equal(

        "Local Title",

        @ui
          .dom
          .one("h1")
          .content

      )
      assert_equal(

        "Pushed Note",

        @ui
          .dom
          .one("p")
          .content

      )
    end

    def test_api_patch__rejects_malformed_nesting
      api = Server::Registry.new.build(BoardFacet, @record)

      [nil, "root", [], ["items", "2"], ["root", "items"], ["root", ["items"]]].each do |bad|
        assert_raises(ArgumentError) {
          api.patch(
            nesting: bad,
            attributes: { note: "x" }
          )
        }
      end
      assert_equal(
        ["root"],
        api.patch(
          nesting: ["root"],
          attributes: {}
        )[:payload][:nesting]
      )
    end
  end
end
