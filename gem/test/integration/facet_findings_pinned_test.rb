# frozen_string_literal: true

require_relative("../test_helper")
require_relative("support/bus_assertions")
require(
  "fixtures/changeset_profile_facet"
)
require(
  "fixtures/findings_pinned_facets"
)
require("ostruct")

module Interfacets
  # Facet tests that pin the CURRENT BEHAVIOR of known behaviors that
  # are possible bugs or sharp edges. When one of these fails after a fix, update
  # the test rather than reverting the fix.
  class FacetFindingsPinnedTest < InterfacetsTest
    include(BusAssertions)

    F = Test::Findings

    def ui_for(facet, path: "/u", visit: "/u/1")
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { path => facet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      ui.visit(visit)
      ui
    end

    # NOTE: items given as plain Hashes are wrapped in OpenStruct, so the client
    # can pick the sub-facet from the polymorphic key.
    def test_d05_polymorphic_collection__of_hashes_renders
      F.item_class = ->(**h) { h }
      ui = ui_for(
        F::HashPoly::Page,
        path: "/pages",
        visit: "/pages/1"
      )
      assert_equal(

        ["text:Hello World", "image:u.png"],

        ui
          .dom
          .all("p")
          .map(&:content)

      )
    end

    # NOTE: the identical facet renders when the items are OpenStructs.
    def test_d05_control_polymorphic_collection__of_openstructs_renders
      F.item_class = ->(**h) { OpenStruct.new(**h) }
      ui = ui_for(
        F::HashPoly::Page,
        path: "/pages",
        visit: "/pages/1"
      )
      assert_equal(

        ["text:Hello World", "image:u.png"],

        ui
          .dom
          .all("p")
          .map(&:content)

      )
    end

    # NOTE: a sub-facet that does not declare the polymorphic key as an accessor
    # raises a descriptive error naming the type, instead of crashing the client with NoMethodError
    # 'view'.
    def test_b1_11_sub_facet__without_the_polymorphic_key_raises_a_descriptive_error
      F.page_rec = F::PageRec.new(

        1,
        [F::Block.new("t", "hello", "text"), F::Pic.new("i", "a.png", "image")]

      )
      message = "Polymorphic type \"text\" of association 'blocks' must declare accessor(:_type) " \
                "(the polymorphic_key), or the client cannot pick its facet"
      assert_bus_error(
        inline: [ArgumentError, message]
      ) {
        ui_for(
          F::NoKeyPage,
          path: "/pages",
          visit: "/pages/1"
        )
      }
    end

    # NOTE: order_changed? means "the id sequence differs from the baseline",
    # so adding one item (nothing reordered or removed) makes it true; the added item is also listed
    # in added, and any? is true because of added (not as a side effect of order_changed?).
    def test_b1_07_adding_an_item__sets_order_changed_true
      profile = Test::ProfileRecord.new(
        "1",
        "Ada",
        "a@x",
        [],
        Test::ProfileAddressRecord.new("L", "N1"),
        [Test::ProfilePhoneRecord.new("p1", "home", "111")]
      )
      Test::ChangesetProfileFacet.db = { "1" => profile }
      ui = ui_for(
        Test::ChangesetProfileFacet,
        path: "/profiles",
        visit: "/profiles/1"
      )
      text = ->(id) {
        ui
          .dom
          .one("##{id}")
          .content
      }

      assert_equal(
        "false",
        text.("phones-order-changed")
      )
      ui
        .dom
        .one("button", content: "Add Phone")
        .trigger("onClick")

      assert_equal(
        '["999"]',
        text.("phones-added")
      )
      assert_equal(
        "true",
        text.("phones-order-changed")
      )
      assert_equal("[]", text.("phones-removed"))
      assert_equal("true", text.("phones-any"))
    end

    # NOTE: removing an item changes the id sequence too, and any? is true
    # because of removed.
    def test_b1_07_removing_an_item__sets_order_changed_true
      profile = Test::ProfileRecord.new(
        "1",
        "Ada",
        "a@x",
        [],
        Test::ProfileAddressRecord.new("L", "N1"),
        [Test::ProfilePhoneRecord.new("p1", "home", "111"),
          Test::ProfilePhoneRecord.new("p2", "work", "222")]
      )
      Test::ChangesetProfileFacet.db = { "1" => profile }
      ui = ui_for(
        Test::ChangesetProfileFacet,
        path: "/profiles",
        visit: "/profiles/1"
      )
      text = ->(id) {
        ui
          .dom
          .one("##{id}")
          .content
      }

      assert_equal("false", text.("phones-any"))
      ui
        .dom
        .one(
          "button",
          content: "Remove First Phone"
        )
        .trigger("onClick")

      assert_equal(
        '["111"]',
        text.("phones-removed")
      )
      assert_equal("[]", text.("phones-added"))
      assert_equal(
        "true",
        text.("phones-order-changed")
      )
      assert_equal("true", text.("phones-any"))
    end

    # NOTE: accessors have no default; a nil store value stays nil after a server action.
    def test_b1_16_nil_accessor__stays_nil_after_a_server_action
      F.rec = F::Rec.new(1, "x", nil, [])
      ui = ui_for(F::RootDefaults)
      assert_equal(

        "nick=",

        ui
          .dom
          .one("#n")
          .content

      )

      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      assert_nil(F.rec.nick)
    end

    # NOTE: CURRENT BEHAVIOR (possible bug): with no builder:, saving a client-built item
    # calls store.association(:items).build, which a Struct store does not have.
    def test_b1_13_default_builder__needs_activerecord_like_association
      F.rec = F::Rec.new(1, "x", nil, [])
      ui = ui_for(F::RootDefaults)
      ui
        .dom
        .one("button", content: "add")
        .trigger("onClick")

      error = assert_raises(NoMethodError) {
        ui
          .dom
          .one("button", content: "save")
          .trigger("onClick")
      }
      assert_equal(

        "undefined method 'association' for an instance of Interfacets::Test::Findings::Rec",
        error.message

      )
    end

    # NOTE: the framework's own role method is entity_role, so `role` is a free attribute
    # name.
    def test_b1_14_accessor_named_role__is_allowed
      ui = ui_for(F::RoleFacet)
      assert_equal(

        ["role=admin"],

        ui
          .dom
          .all("p")
          .map(&:content)

      )
    end

    # NOTE: names of Entity methods the bus relies on cannot be declared as accessors.
    def test_b1_14_reserved_names__are_rejected_for_associations_and_actions
      klass = Class.new(Interfacets::Shared::Entity)
      assert_raises(ArgumentError) { klass.association(:root) }
      assert_raises(ArgumentError) { klass.action(:record) }
      error = assert_raises(ArgumentError) { klass.accessor(:errors) }
      assert_includes(
        error.message,
        "Accessor name 'errors' is reserved"
      )
      assert_raises(ArgumentError) { klass.accessor(:entity_role) }
    end

    # NOTE: an anonymous (Module.new) facet cannot be resolved by the client, which looks
    # facets up by constant name, so the server rejects it with a descriptive error.
    def test_b1_15_anonymous_facet_module__raises_a_descriptive_error
      anonymous = Module.new do
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )
        view { |u| render_to(:dom) { |c| c.p("hi #{u.id}") } }
        entity_base { accessor(:id) }
        server_entity { find { |_id, **| build(self, F::RoleRec.new(1, "a")) } }
      end
      error = assert_raises(ArgumentError) { ui_for(anonymous) }
      assert_match(
        /must be a named module/,
        error.message
      )
    end

    # NOTE: the first nesting element must be "root"; a raw event is validated like
    # Api#patch. (ArgumentError inline; under NODO=1 the mruby error arrives as a RuntimeError with
    # the same message.)
    def test_b2_09_first_nesting_element__bogus_is_rejected
      ui = ui_for(
        F::NameSpanFacet,
        path: "/things",
        visit: "/things/1"
      )
      assert_equal(

        "alice",

        ui
          .dom
          .one("span")
          .content

      )

      error = assert_raises(StandardError) {
        ui.patch(
          { "name" => "x" },
          nesting: ["bogus"]
        )
      }
      assert_match(
        /malformed nesting \["bogus"\]/,
        error.message
      )
    end

    def test_b2_09_control__root_nesting_patches_the_root
      ui = ui_for(
        F::NameSpanFacet,
        path: "/things",
        visit: "/things/1"
      )
      ui.patch(
        { "name" => "y" },
        nesting: ["root"]
      )
      assert_equal(

        "y",

        ui
          .dom
          .one("span")
          .content

      )
    end
  end
end
