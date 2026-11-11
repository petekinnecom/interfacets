# frozen_string_literal: true

require_relative("../test_helper")
require_relative("support/bus_assertions")
require(
  "fixtures/association_parent_defaults_facets"
)

module Interfacets
  # Inventory C4 (nil values and on_build inside associations), C7 (associations
  # declared in entity_base and extended per role, i.e. Association#dup_for)
  # and C8 (parent entity access from a child, tutorial 2).
  class FacetAssociationParentDefaultsTest < InterfacetsTest
    include(BusAssertions)

    AP = Test::AssociationParentDefaults
    Item = AP::Item
    Address = AP::Address
    Order = AP::Order
    OrderFacet = AP::OrderFacet

    def ui_for(facet, path)
      bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]
      )
      router = Server::BasicRouter.new(
        bus: bus,
        paths: { path => facet }
      )
      Test::UiSimulator.new(bus: bus, router: router)
    end

    def setup
      super
      @record = Order.new(
        "1",
        "Ord",
        Address.new("a1", nil, nil),
        [Item.new("i1", "first", nil), Item.new("i2", "second", 5)]
      )
      AP.record = @record
      @ui = ui_for(OrderFacet, "/o")
      @ui.visit("/o/1")
    end

    def text(id)
      @ui
        .dom
        .one("p##{id}")
        .content
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end
    def test_reference__unset_values_are_nil
      assert_equal("city=", text("city"))
      assert_equal("addr=Ord - ", text("addr"))
    end

    def test_reference__value_can_be_set_and_cleared_to_nil
      click("set_city")
      assert_equal("city=Paris", text("city"))
      click("clear_city")
      assert_equal("city=", text("city"))
    end

    def test_reference__store_value_is_shown
      @record.address.city = "Berlin"
      @ui.visit("/o/1")
      assert_equal("city=Berlin", text("city"))
    end

    def test_collection_items__unset_values_are_nil
      assert_equal(

        ["item=i1:first::Ord", "item=i2:second:5:Ord"],
        @ui
          .dom
          .all("p.item")
          .map(&:content)

      )
    end

    def test_save__unset_values_are_not_written_to_the_store
      # B1-16: nothing invents values for nil attributes, so a save leaves them nil.
      click("save")
      assert_nil(@record.address.city)
      assert_nil(@record.address.state)
      assert_nil(

        @record
          .items
          .first
          .qty

      )
    end
    def test_on_build__assigns_initial_values_to_a_built_collection_item
      click("add_item")
      assert_equal(

        "item=:" + ":1:Ord",
        @ui
          .dom
          .all("p.item")
          .last
          .content

      )
    end

    def test_build__attributes_override_on_build
      click("add_item_qty_5")
      assert_equal(

        "item=::5:Ord",
        @ui
          .dom
          .all("p.item")
          .last
          .content

      )
    end

    def test_on_build__assigns_initial_values_to_a_built_reference
      click("build_address")
      assert_equal(
        "city=Springfield",
        text("city")
      )
      assert_equal("addr=Ord - XX", text("addr"))
    end

    def test_on_build__values_are_the_baseline_not_edits
      click("add_item")
      # on_build set qty and the label is blank (invalid), but nothing is dirty and no error shows
      # yet
      assert_equal(

        "changed=false error_visible=false",
        @ui
          .dom
          .all("p.item-state")
          .last
          .content

      )
    end

    def test_build__attributes_are_part_of_the_baseline
      click("add_item_qty_5")
      assert_equal(

        "changed=false error_visible=false",
        @ui
          .dom
          .all("p.item-state")
          .last
          .content

      )
    end

    def test_on_build__does_not_touch_existing_items
      click("add_item")
      assert_equal(

        "item=i1:first::Ord",
        @ui
          .dom
          .all("p.item")
          .first
          .content

      )
    end
    def test_reference__reads_parent_attributes_on_client
      assert_equal("addr=Ord - ", text("addr"))
    end

    def test_parent__reads_see_unsaved_client_edits
      click("rename")
      assert_equal(
        "addr=Renamed - ",
        text("addr")
      )
      assert_equal(

        "Renamed",
        @ui
          .dom
          .all("p.item")
          .first
          .content
          .split(":")
          .last

      )
      assert_equal("Ord", @record.name)
    end

    def test_collection_items__read_parent_attributes_on_client
      assert_equal(
        %w[Ord Ord],
        @ui
          .dom
          .all("p.item")
          .map {
            _1
              .content
              .split(":")
              .last
          }
      )
    end

    def test_parent__of_the_root_entity_is_nil
      assert_equal("grand=nil", text("grand"))
    end

    def test_parent__is_the_root_entity_object
      assert_equal("tag=client:true", text("tag"))
    end
    def test_association_extensions__role_specific_are_isolated_per_role
      # client-only helper (client_entity reference block) renders fine on the client
      assert_equal("tag=client:true", text("tag"))
      # server-only helper (server_entity reference block) uses server parent
      click("capture_parent")
      assert_equal("server:Ord", @record.audit)
    end

    def test_association_extensions__server_only_is_not_callable_on_the_client
      assert_bus_error(
        inline: [NoMethodError, "undefined method 'server_tag' for an instance of Interfacets::Test::AssociationParentDefaults::OrderFacet::EntityBase.address"],
        nodo: ["NoMethodError", "undefined method 'server_tag' for #<Class:0xXXXXXX>"],
      ) { click("call_server_helper") }
    end
    Owner = AP::Owner
    Card = AP::Card
    Badge = AP::Badge
    Page = AP::Page

    def test_mount_block__extends_facet_keeping_base_associations_view_and_adding_new
      AP.record = Page.new(
        "p",
        Card.new(
          "c",
          "hello",
          Owner.new("o", "Ann"),
          Badge.new("b", nil)
        )
      )
      ui = ui_for(AP::PageFacet, "/pg")
      ui.visit("/pg/p")

      # base facet's view, association, and accessors still work
      assert_equal(

        "hello by Ann",
        ui
          .dom
          .one("h2")
          .content

      )
      assert_equal(

        "shown-by-base-view",
        ui
          .dom
          .one("p.base")
          .content

      )
      assert_equal(

        "owner=Ann",
        ui
          .dom
          .one("p#owner")
          .content

      )
      # extension: client method, accessor, new association
      assert_equal(

        "HELLO",
        ui
          .dom
          .one("p#banner")
          .content

      )
      assert_equal(

        "badge=",
        ui
          .dom
          .one("p#badge")
          .content

      )
    end

    def test_mount_block__extension_does_not_leak_into_the_base_facet
      AP.record = Page.new(
        "p",
        Card.new(
          "c",
          "hello",
          Owner.new("o", "Ann"),
          Badge.new("b", nil)
        )
      )
      ui = ui_for(AP::PlainPageFacet, "/plain")
      ui.visit("/plain/p")
      assert_equal(

        "hello by Ann",
        ui
          .dom
          .one("h2")
          .content

      )
      assert_equal(

        "false",
        ui
          .dom
          .one("p#has-badge")
          .content

      )
      assert_equal(

        "false",
        ui
          .dom
          .one("p#has-shout")
          .content

      )
    end
  end
end
