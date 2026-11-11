# frozen_string_literal: true

require_relative("../test_helper")
require("ostruct")
require(
  "fixtures/validation_associations_facets"
)

module Interfacets
  # Validation on nested associations (a reference and a collection) as seen
  # through the simulated DOM.
  class FacetValidationAssociationsTest < InterfacetsTest
    V = Test::ValidationAssociations
    PersonFacet = V::PersonFacet
    Address = V::Address
    Phone = V::Phone
    Billing = V::Billing
    Note = V::Note

    def setup
      super
      V.record = OpenStruct.new(
        saved: false,
        name: "Pat",
        address: Address.new(""),
        billing: Billing.new(""),
        note: Note.new(""),
        memo: Note.new("ok"),
        phones: [Phone.new(1, "123"), Phone.new(2, "abc")],
      )
    end

    def new_ui
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/people" => PersonFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      ui.visit("/people/1")
      ui
    end

    def text(ui, selector)
      ui
        .dom
        .one(selector)
        .content
        .to_s
    end

    def test_reference__validates_its_own_attributes
      ui = new_ui
      assert_equal(
        "can't be blank|is too short (minimum is 3)",
        text(ui, "#city-all")
      )
      assert_equal(
        "false",
        text(ui, "#city-valid")
      )

      ui
        .dom
        .one("#city-input")
        .trigger("onChange", "ab")
      assert_equal(
        "is too short (minimum is 3)",
        text(ui, "#city-all")
      )

      ui
        .dom
        .one("#city-input")
        .trigger("onChange", "Paris")
      assert_equal("", text(ui, "#city-all"))
      assert_equal(
        "true",
        text(ui, "#city-valid")
      )
    end

    def test_reference__error_visibility_follows_the_reference_not_the_parent
      ui = new_ui
      assert_equal(
        "",
        text(ui, "#city-visible"),
        "pristine reference error is hidden"
      )

      ui
        .dom
        .one("#city-input")
        .trigger("onBlur")
      assert_equal(
        "can't be blank|is too short (minimum is 3)",
        text(ui, "#city-visible")
      )
    end

    def test_collection_items__validate_independently
      ui = new_ui
      assert_equal(
        "true",
        text(ui, "#phone-0-valid")
      )
      assert_equal("", text(ui, "#phone-0-all"))
      assert_equal(
        "false",
        text(ui, "#phone-1-valid")
      )
      assert_equal(
        "is invalid",
        text(ui, "#phone-1-all")
      )
      assert_equal(
        "",
        text(ui, "#phone-1-visible"),
        "pristine item error is hidden"
      )

      ui
        .dom
        .one("#phone-1-input")
        .trigger("onChange", "x9")
      assert_equal(
        "is invalid",
        text(ui, "#phone-1-visible"),
        "edited item error is visible"
      )
      assert_equal(
        "",
        text(ui, "#phone-0-visible")
      )

      ui
        .dom
        .one("#phone-0-input")
        .trigger("onChange", "bad")
      assert_equal(
        "is invalid",
        text(ui, "#phone-0-all")
      )

      ui
        .dom
        .one("#phone-1-input")
        .trigger("onChange", "555")
      assert_equal(
        "true",
        text(ui, "#phone-1-valid")
      )
      assert_equal("", text(ui, "#phone-1-all"))
    end

    def test_parent_validity__includes_validated_association_errors
      ui = new_ui
      assert_equal(
        "false",
        text(ui, "#city-valid")
      )
      assert_equal(
        "false",
        text(ui, "#phone-1-valid")
      )
      assert_equal(
        "false",
        text(ui, "#person-valid")
      )
      assert_equal(
        "{}",
        text(ui, "#person-errors"),
        "child errors stay on the child"
      )

      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      refute(V.record.saved)
    end

    def test_server_action__runs_once_validated_children_are_valid
      ui = new_ui
      ui
        .dom
        .one("#city-input")
        .trigger("onChange", "Paris")
      ui
        .dom
        .one("#phone-1-input")
        .trigger("onChange", "555")
      assert_equal(
        "true",
        text(ui, "#person-valid")
      )

      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      assert(V.record.saved)
    end

    def test_mounts__are_not_validated_unless_asked
      ui = new_ui
      ui
        .dom
        .one("#city-input")
        .trigger("onChange", "Paris")
      ui
        .dom
        .one("#phone-1-input")
        .trigger("onChange", "555")
      assert_equal(

        "",

        V
          .record
          .note
          .text,
        "mounted note is invalid"

      )
      assert_equal(
        "true",
        text(ui, "#person-valid")
      )

      V
        .record
        .memo
        .text = ""
      ui = new_ui
      ui
        .dom
        .one("#city-input")
        .trigger("onChange", "Paris")
      ui
        .dom
        .one("#phone-1-input")
        .trigger("onChange", "555")
      assert_equal(
        "false",
        text(ui, "#person-valid"),
        "mount(validated: true) is validated"
      )
    end

    def test_validated_false__association_does_not_affect_parent_validity
      ui = new_ui
      ui
        .dom
        .one("#city-input")
        .trigger("onChange", "Paris")
      ui
        .dom
        .one("#phone-1-input")
        .trigger("onChange", "555")
      assert_equal(

        "",

        V
          .record
          .billing
          .code,
        "billing is invalid"

      )
      assert_equal(
        "true",
        text(ui, "#person-valid")
      )
    end

    def test_parent_validation__still_blocks_server_action
      new_ui
      V.record.name = ""
      ui = new_ui
      assert_equal(
        "false",
        text(ui, "#person-valid")
      )
      assert_equal(
        "can't be blank",
        text(ui, "#person-name-errors")
      )

      ui
        .dom
        .one("button", content: "save")
        .trigger("onClick")
      refute(V.record.saved)
    end

    def test_parent_submitted_and_touch__reveal_validated_child_errors
      ui = new_ui
      assert_equal("", text(ui, "#city-visible"))
      ui
        .dom
        .one(
          "button",
          content: "submit_person"
        )
        .trigger("onClick")
      assert_equal(
        "can't be blank|is too short (minimum is 3)",
        text(ui, "#city-visible")
      )
      assert_equal(
        "is invalid",
        text(ui, "#phone-1-visible")
      )

      ui = new_ui
      ui
        .dom
        .one(
          "button",
          content: "touch_person"
        )
        .trigger("onClick")
      assert_equal(
        "can't be blank|is too short (minimum is 3)",
        text(ui, "#city-visible")
      )
      assert_equal(
        "is invalid",
        text(ui, "#phone-1-visible")
      )
    end
  end
end
