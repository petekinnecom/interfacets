# frozen_string_literal: true

require_relative("../test_helper")
require_relative(
  "../fixtures/collection_proxy_facet"
)

module Interfacets
  # The Array-like API of a collection (CollectionProxy) used from a view, plus
  # the collection changeset (added/removed/modified/order_changed?) and
  # collection revert, all observed through rendered output.
  class FacetCollectionProxyTest < InterfacetsTest
    Item = Interfacets::Test::ProxyItemRecord
    List = Interfacets::Test::ProxyListRecord
    ListFacet = Interfacets::Test::CollectionProxyFacet

    def setup
      super
      @record = List.new(
        "1",
        "",
        [Item.new("i1", "a", 1), Item.new("i2", "b", 2), Item.new("i3", "c", 3)],
      )
      ListFacet.db = { "1" => @record }
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/lists" => ListFacet }
      )
      @ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      @ui.visit("/lists/1")
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def text(id)
      @ui
        .dom
        .one("##{id}")
        .content
    end

    def assert_pristine
      assert_equal("a1,b2,c3", text("items"))
      assert_equal("false", text("changed"))
      assert_equal("false", text("order-changed"))
      assert_equal("", text("added"))
      assert_equal("", text("removed"))
      assert_equal("", text("modified"))
    end

    def test_collection_proxy__initial_render_is_pristine
      assert_pristine
      assert_equal("3", text("size"))
    end

    def test_element_readers__return_entities_or_nil
      click("first")
      assert_equal("a1", text("result"))
      click("last")
      assert_equal("c3", text("result"))
      click("index")
      assert_equal("b2", text("result"))
      click("at")
      assert_equal("c3", text("result"))
      click("index out of range")
      assert_equal("nil", text("result"))
    end

    def test_size__aliases_and_empty
      click("size/length/count/empty?")
      assert_equal("3/3/3/false", text("result"))

      click("clear")
      click("size/length/count/empty?")
      assert_equal("0/0/0/true", text("result"))
    end

    def test_enumerable_methods__yield_entities
      click("enumerable")
      assert_equal(
        "abc|2|3|true|a0b1c2|a",
        text("result")
      )
    end

    def test_filtering_and_ordering_methods__return_new_views_and_leave_the_collection_alone
      click("select")
      assert_equal(
        "CollectionProxy:b2,c3",
        text("result")
      )
      click("reject")
      assert_equal("a1", text("result"))
      click("take/drop")
      assert_equal("a1,b2|c3", text("result"))
      click("take_while/drop_while")
      assert_equal("a1,b2|c3", text("result"))
      click("reverse")
      assert_equal("c3,b2,a1", text("result"))
      click("sort_by")
      assert_equal("c3,b2,a1", text("result"))
      click("sort block")
      assert_equal("c3,b2,a1", text("result"))
      click("uniq")
      assert_equal("a1,b2", text("result"))
      click("compact")
      assert_equal("a1,b2,c3", text("result"))
      click("slice")
      assert_equal("a1,b2|c3", text("result"))

      assert_equal("a1,b2,c3", text("items"))
      assert_equal("false", text("changed"))
    end

    def test_uniq_and_sort__without_a_block
      click("uniq plain")
      assert_equal("a1,b2,c3", text("result"))

      # CURRENT BEHAVIOR (possible surprise): a plain sort compares the
      # underlying records, which only works if the record type is comparable.
      click("sort plain")
      assert_match(/\Araised:/, text("result"))
    end

    def test_derived_collection__tracks_its_own_changes_and_reverts
      click("derived proxy changes")
      assert_equal(
        "false|true|false|a1,b2,c3",
        text("result")
      )
      # the source collection is untouched
      assert_pristine
    end

    def test_build__is_only_available_on_the_association_collection
      click("build on derived proxy")
      assert_equal(
        "raised:Cannot build on standalone CollectionProxy",
        text("result")
      )
    end

    def test_build__appends_a_new_item_without_an_existing_baseline
      click("build")

      assert_equal("a1,b2,c3,n9", text("items"))
      assert_equal("4", text("size"))
      assert_equal("true", text("changed"))
      assert_equal("n", text("added"))
      assert_equal("", text("removed"))
      assert_equal("", text("modified"))
      # CURRENT BEHAVIOR (possible surprise): adding an item counts as an
      # order change because the id list differs from the baseline's.
      assert_equal("true", text("order-changed"))
    end

    def test_build__of_a_draft_without_an_id
      click("build draft without id")

      assert_equal("a1,b2,c3,d5", text("items"))
      assert_equal("d", text("added"))
      assert_equal("true", text("changed"))
    end

    def test_push_and_append__move_items_to_the_end_and_flag_order
      click("push")
      assert_equal("b2,c3,a1", text("items"))
      assert_equal("true", text("order-changed"))
      assert_equal("true", text("changed"))
      assert_equal("", text("added"))
      assert_equal("", text("removed"))

      click("revert proxy")
      assert_pristine

      click("append")
      assert_equal("b2,c3,a1", text("items"))
      assert_equal("true", text("order-changed"))
    end

    def test_pop_and_shift__return_the_removed_entity
      click("pop")
      assert_equal("c3", text("result"))
      assert_equal("a1,b2", text("items"))
      assert_equal("c", text("removed"))
      assert_equal("true", text("changed"))

      click("shift")
      assert_equal("a1", text("result"))
      assert_equal("b2", text("items"))
      assert_equal("a,c", text("removed"))  # reported in baseline order
    end

    def test_unshift_and_insert__reposition_items
      click("unshift")
      assert_equal("c3,a1,b2", text("items"))
      assert_equal("true", text("order-changed"))

      click("revert proxy")
      click("insert")
      assert_equal("a1,c3,b2", text("items"))
      assert_equal("true", text("order-changed"))
    end

    def test_index_assignment__replaces_the_item_in_place
      click("index assign")

      assert_equal("c3,b2,c3", text("items"))
      assert_equal("a", text("removed"))
      assert_equal("true", text("changed"))
    end

    def test_delete_and_delete_at__remove_and_return_the_item
      click("delete")
      assert_equal("b2", text("result"))
      assert_equal("a1,c3", text("items"))
      assert_equal("b", text("removed"))

      click("delete_at")
      assert_equal("a1", text("result"))
      assert_equal("c3", text("items"))
      assert_equal("a,b", text("removed"))  # reported in baseline order
    end

    def test_clear__removes_everything_and_revert_restores_it
      click("clear")
      assert_equal("", text("items"))
      assert_equal("0", text("size"))
      assert_equal("a,b,c", text("removed"))
      assert_equal("true", text("changed"))

      click("revert proxy")
      assert_pristine
    end

    def test_concat__appends_items
      click("concat")
      assert_equal("a1,b2,c3,a1", text("items"))
      assert_equal("4", text("size"))
    end

    def test_replace__reorders_the_collection
      click("replace reversed")

      assert_equal("c3,b2,a1", text("items"))
      assert_equal("true", text("order-changed"))
      assert_equal("", text("added"))
      assert_equal("", text("removed"))
      assert_equal("true", text("changed"))
    end

    def test_item_edit__marks_it_modified_without_order_change
      click("edit first")

      assert_equal("A1,b2,c3", text("items"))
      assert_equal("A", text("modified"))
      assert_equal("", text("added"))
      assert_equal("", text("removed"))
      assert_equal("false", text("order-changed"))
      assert_equal("true", text("changed"))
    end

    def test_added_item__is_not_reported_as_modified_when_edited
      click("build")
      click("edit first")
      assert_equal("A", text("modified"))
      assert_equal("n", text("added"))
    end

    def test_removed_item__edited_is_reported_removed_not_modified
      click("edit first")
      click("shift")

      assert_equal("", text("modified"))
      assert_equal("A", text("removed"))
    end

    def test_reordering__back_to_the_original_order_clears_the_change
      click("replace reversed")
      click("replace reversed")

      assert_pristine
    end

    def test_proxy_revert__undoes_adds_removes_edits_and_order
      click("edit first")
      click("build")
      click("shift")
      click("replace reversed")
      assert_equal("true", text("changed"))

      click("revert proxy")

      assert_pristine
    end

    def test_changeset_revert__matches_reverting_the_proxy
      click("edit first")
      click("pop")

      click("revert changeset")

      assert_pristine
    end

    def test_entity_revert__restores_collection_contents
      click("edit first")
      click("pop")

      click("revert via entity")

      assert_pristine
    end

    def test_revert__restores_a_removed_edited_item_to_its_original_value
      click("edit first")
      click("shift")
      click("revert proxy")

      assert_pristine
    end
  end
end
