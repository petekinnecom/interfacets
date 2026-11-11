# frozen_string_literal: true

require_relative("../test_helper")
require(
  "fixtures/association_collection_facets"
)

module Interfacets
  # Inventory C10-C12: creating/removing collection items from the client,
  # the deletion semantics of the default collection setter, `on_missing:`
  # handlers and StaleObjectError, all driven through a simulated browser that
  # clicks buttons and saves to a server entity.
  class FacetAssociationCollectionTest < InterfacetsTest
    AC = Test::AssociationCollection
    Item = AC::Item
    Todo = AC::Todo

    def setup
      super
      AC.calls = []
      AC.received = []
    end

    def visit(facet, record)
      AC.record = record
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]
      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/todos" => facet }
      )
      @ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      @ui.visit("/todos/1")
      @ui
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def rows
      @ui
        .dom
        .all("div")
        .map(&:content)
    end

    def record
      Todo.new(
        1,
        [Item.new("a", "A"), Item.new("b", "B")]
      )
    end

    def facet
      AC::List
    end
    def test_collection_save__client_built_item_is_created_on_the_server
      todo = record
      visit(facet, todo)

      click("Add")
      assert_equal(
        ["\"a\":A", "\"b\":B", "nil:New"],
        rows
      )
      assert_equal(
        2,
        todo.items.size,
        "nothing reaches the server before save"
      )

      click("Save")

      assert_equal(3, todo.items.size)
      assert_equal(
        [Item.new("a", "A"), Item.new("b", "B"), Item.new(nil, "New")],
        todo.items
      )
      assert_equal(
        ["\"a\":A", "\"b\":B", "nil:New"],
        rows
      )
    end

    def test_collection_build__through_the_association_object_creates_an_item
      todo = record
      visit(facet, todo)

      click("Add Via Association")
      click("Save")

      assert_equal(3, todo.items.size)
      assert_equal(
        Item.new(nil, "Assoc"),
        todo.items.last
      )
    end

    def test_collection_save__several_new_items_are_all_created_even_without_identifiers
      todo = record
      visit(facet, todo)

      click("Add")
      click("Add Via Association")
      click("Save")

      assert_equal(
        %w[A B New Assoc],
        todo.items.map(&:title)
      )
    end

    def test_collection_remove__item_on_the_client_is_removed_from_the_server
      todo = record
      visit(facet, todo)

      click("Remove A")
      assert_equal(["\"b\":B"], rows)
      assert_equal(
        2,
        todo.items.size,
        "nothing reaches the server before save"
      )

      click("Save")

      assert_equal(
        [Item.new("b", "B")],
        todo.items
      )
      assert_equal(["\"b\":B"], rows)
    end

    def test_collection_remove__every_item_empties_the_server_collection
      todo = record
      visit(facet, todo)

      click("Remove A")
      click("Remove B")
      click("Save")

      assert_equal([], todo.items)
      assert_equal([], rows)
    end

    def test_collection_edit__existing_item_updates_in_place_by_identifier
      todo = record
      first = todo.items.first
      visit(facet, todo)

      click("Edit A")
      click("Save")

      assert_same(first, todo.items.first)
      assert_equal("A!", first.title)
      assert_equal(["\"a\":A!", "\"b\":B"], rows)
    end

    def test_collection_items__are_matched_by_identifier_not_position
      todo = record
      first, second = todo.items
      visit(facet, todo)

      click("Remove A")
      click("Edit B")
      click("Save")

      assert_equal([second], todo.items)
      assert_equal("B!", second.title)
      assert_equal("A", first.title)
    end

    def test_collection_save__drops_items_added_concurrently_by_someone_else
      # The documented "deletion complexities": the default setter replaces the
      # collection with exactly what the client sent.
      todo = record
      visit(facet, todo)
      bobs = Item.new("c", "C")
      todo.items << bobs

      click("Edit A")
      click("Save")

      assert_equal(%w[a b], todo.items.map(&:id))
      refute_includes(todo.items, bobs)
      assert_equal(["\"a\":A!", "\"b\":B"], rows)
    end

    def test_collection_setter__custom_noop_leaves_unsent_items_alone
      # tutorial: with a noop setter and a builder that adds to the collection,
      # items are only removed when explicitly destroyed.
      todo = record
      visit(AC::NoopSetter, todo)

      todo.items << Item.new("c", "C")
      click("Add")
      click("Save")

      assert_equal(
        ["a", "b", "c", nil],
        todo.items.map(&:id)
      )
      assert_equal(

        "New",
        todo
          .items
          .last
          .title

      )
    end
    def stale_scenario(facet, todo = record)
      visit(facet, todo)
      # someone else deletes "b" after the client loaded the list
      todo.items.reject! { _1.id == "b" }
      click("Edit A")
      todo
    end

    # X-07: a collection item that is not a Hash is a malformed payload; it is rejected
    # before anything is built.
    def test_collection_items__non_hash_incoming_item_is_rejected_before_building
      todo = record
      visit(facet, todo)
      api = (
        Server::BasicRouter
          .new(
            bus: Server::Bus.new(
              root_url: "root_url",
              asset_paths: [File.expand_path("../fixtures", __dir__)]
            ),
            paths: { "/todos" => facet },
          )
          .call("/todos/1")
      )
      event = {
        "id" => "x", "from" => "client", "to" => "server",
        "nesting" => ["root"], "action" => "save",
        "payload" => { "attributes" => { "items" => [1] } }
      }

      err = assert_raises(
        Shared::Entities::Bus::InvalidAction
      ) { api.handle(event) }

      assert_equal(
        "invalid item in collection 'items': expected a Hash, got Integer",
        err.message
      )
      assert_equal(2, todo.items.size)
    end

    def test_on_missing__missing_item_raises_stale_object_error_by_default
      todo = stale_scenario(facet)

      err = assert_raises(
        Shared::Entities::StaleObjectError
      ) { click("Save") }

      assert_equal(
        "Stale object in collection 'items' with id 'b' not found on server",

        err.message
      )
      assert_kind_of(
        Shared::Entities::Bus::StaleObjectError,
        err
      )
      # B1-08: the stale id is found before any item is merged, so item "a",
      # which precedes the stale "b", is left untouched on the server.
      assert_equal(

        "A",
        todo
          .items
          .first
          .title

      )
    end

    def test_stale_items__detected_by_the_custom_identifier_before_any_merge
      todo = Todo.new(
        1,
        [AC::UuidItem.new("u1", "A"), AC::UuidItem.new("u2", "B")]
      )
      visit(AC::UuidList, todo)
      todo.items.reject! { _1.uuid == "u2" }
      click("Edit A")

      err = assert_raises(
        Shared::Entities::StaleObjectError
      ) { click("Save") }

      assert_equal(

        "Stale object in collection 'items' with id 'u2' not found on server",
        err.message

      )
      assert_equal(
        ["A"],
        todo.items.map(&:title),
        "the item before the stale one is untouched"
      )
    end

    def test_stale_items__new_items_without_identifier_are_never_stale
      todo = record
      visit(facet, todo)
      click("Add")

      click("Save")

      assert_equal(
        %w[A B New],
        todo.items.map(&:title)
      )
    end

    def test_on_missing__explicit_raise_behaves_like_the_default
      stale_facet = AC::RaisePolicy
      stale_scenario(stale_facet)

      assert_raises(
        Shared::Entities::StaleObjectError
      ) { click("Save") }
    end

    def test_on_missing__unknown_policy_raises_stale_object_error
      stale_facet = AC::BogusPolicy
      stale_scenario(stale_facet)

      err = assert_raises(
        Shared::Entities::StaleObjectError
      ) { click("Save") }
      assert_match(
        /Stale object in collection 'items' with id 'b'/,
        err.message
      )
    end

    def test_on_missing__nil_policy_falls_back_to_raise
      stale_facet = AC::NilPolicy
      stale_scenario(stale_facet)

      assert_raises(
        Shared::Entities::StaleObjectError
      ) { click("Save") }
    end
    %i[drop ignore omit prune].each do |policy|
      define_method(
        "test_on_missing_#{policy}__silently_drops_the_missing_item"
      ) do
        stale_facet = AC.const_get(
          "#{policy.to_s.capitalize}Policy"
        )
        todo = stale_scenario(stale_facet)

        click("Save")

        assert_equal(
          [Item.new("a", "A!")],
          todo.items
        )
        assert_equal(["\"a\":A!"], rows)
      end
    end

    def test_on_missing__dropped_items_do_not_prevent_other_new_items_from_saving
      stale_facet = AC::DropPolicy
      todo = stale_scenario(stale_facet)
      click("Add")

      click("Save")

      assert_equal(
        [Item.new("a", "A!"), Item.new(nil, "New")],
        todo.items
      )
    end

    def test_on_missing_handler__lambda_receives_as_many_arguments_as_its_arity
      handlers = { 0 => AC::Arity0, 1 => AC::Arity1, 2 => AC::Arity2, 3 => AC::Arity3, 4 => AC::Arity4 }

      handlers.each do |arity, stale_facet|
        AC.calls.clear
        todo = stale_scenario(stale_facet)

        click("Save")

        expected = {
          0 => [0],
          1 => [1, "b"],
          2 => [2, "b", "B"],
          3 => [3, "b", "B", "items"],
          4 => [4, "b", "B", "items", "server"],
        }.fetch(arity)
        assert_equal(
          [expected],
          AC.calls,
          "arity #{arity}"
        )
        assert_equal(
          [Item.new("a", "A!")],
          todo.items
        )
      end
    end

    def test_on_missing_handler__variadic_lambda_receives_all_four_arguments
      stale_facet = AC::Variadic
      todo = stale_scenario(stale_facet)

      click("Save")

      received = AC.calls.first
      assert_equal(1, AC.calls.size)
      assert_equal(4, received.size)
      assert_equal("b", received[0])
      assert_equal("B", received[1]["title"])
      assert_equal("items", received[2].name)
      assert_equal(
        [Item.new("a", "A!")],
        todo.items
      )
    end

    def test_on_missing_handler__returning_nil_drops_the_item
      stale_facet = AC::NilOnMissing
      todo = stale_scenario(stale_facet)

      click("Save")

      assert_equal(
        [Item.new("a", "A!")],
        todo.items
      )
    end

    def test_on_missing_handler__returning_the_drop_symbol_drops_the_item
      stale_facet = AC::DropSymbolOnMissing
      todo = stale_scenario(stale_facet)

      click("Save")

      assert_equal(
        [Item.new("a", "A!")],
        todo.items
      )
    end

    def test_on_missing_handler__returning_a_built_entity_merges_the_client_attributes
      stale_facet = AC::Resurrect
      todo = stale_scenario(stale_facet)

      click("Save")

      assert_equal(
        [Item.new("a", "A!"), Item.new("b", "B")],
        todo.items
      )
      assert_equal(["\"a\":A!", "\"b\":B"], rows)
    end

    def test_on_missing_handler__returning_an_entity_of_the_same_collection_uses_its_own_attributes
      # the returned entity is merged with the client's attributes, so a
      # builder-assigned default title is overwritten by the client value.
      stale_facet = AC::ResurrectWithPlaceholder
      todo = stale_scenario(stale_facet)

      click("Save")

      assert_equal(

        "B",
        todo
          .items
          .last
          .title

      )
    end

    def test_on_missing_handler__returning_a_record_merges_the_client_attributes
      # The framework wraps the returned record in an entity, so user code
      # never constructs entities; the client's attributes are applied to it.
      kept = AC::KEPT
      stale_facet = AC::KeptValue
      todo = stale_scenario(stale_facet)

      click("Save")

      assert_equal(
        [Item.new("a", "A!"), Item.new("b", "B")],
        todo.items
      )
      assert_same(kept, todo.items.last)
    end

    def test_on_missing_handler__that_raises_propagates_its_error
      stale_facet = AC::RaisingOnMissing
      stale_scenario(stale_facet)

      err = assert_raises(RuntimeError) { click("Save") }
      assert_equal("custom boom", err.message)
    end
    def test_mount_on_missing__mounted_collections_raise_on_stale_items_by_default
      todo = record
      visit(AC::MountedList, todo)
      todo.items.reject! { _1.id == "b" }
      click("Edit A")

      assert_raises(
        Shared::Entities::StaleObjectError
      ) { click("Save") }
    end

    def test_mount_on_missing__passes_through_to_the_mounted_collection
      todo = record
      visit(AC::MountedListDrop, todo)
      todo.items.reject! { _1.id == "b" }
      click("Edit A")

      click("Save")

      assert_equal(
        [Item.new("a", "A!")],
        todo.items
      )
    end
    def test_collection_builder__nil_server_collection_is_created_from_the_first_built_item
      todo = Todo.new(1, nil)
      visit(facet, todo)
      assert_equal([], rows)

      click("Add")
      click("Save")

      assert_equal(
        [Item.new(nil, "New")],
        todo.items
      )
    end

    def test_collection_builder__with_an_argument_receives_the_incoming_attributes
      todo = record
      visit(AC::BuilderWithArgument, todo)

      click("Add")
      click("Save")

      assert_equal(
        [{ title: "New" }],
        AC.received.map { _1.slice(:title) }
      )
      assert_equal(

        "New",
        todo
          .items
          .last
          .title

      )
    end
  end
end
