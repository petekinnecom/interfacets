# frozen_string_literal: true

require_relative("support/facet_ui_harness")
require(
  "fixtures/template_integration_facets"
)

module Interfacets
  class TemplateIntegrationTest < InterfacetsTest
    include(FacetUiHarness)

    T = Test::TemplateIntegration

    def alice
      Test::Things.thing(name: "Alice")
    end

    def test_template__renders_full_card
      ui = build_ui(T::FullCard, thing: alice)

      # Check Card structure
      card = ui.dom.one("div.card")

      # Check header
      header = card.one("div.card-header")
      assert_equal(
        "Title: Alice",
        header.one("h1").content
      )

      # Check body
      body = card.one("div.card-body")
      assert_equal(
        "Main Content",
        body.one("p").content
      )

      # Check footer
      footer = card.one("div.card-footer")
      assert(
        footer.one(
          "button",
          content: "Footer Action"
        )
      )
    end

    def test_template__with_implicit_main_only
      ui = build_ui(
        T::ImplicitMainOnly,
        thing: alice
      )

      card = ui.dom.one("div.card")

      # No header or footer
      assert_raises(
        Interfacets::Test::Js::Receivers::React::Node::NoMatchesError
      ) do
        card.one("div.card-header")
      end
      assert_raises(
        Interfacets::Test::Js::Receivers::React::Node::NoMatchesError
      ) do
        card.one("div.card-footer")
      end

      # Body exists
      body = card.one("div.card-body")
      assert_equal(
        "Only Body",
        body.one("p").content
      )
    end

    def test_template__nested
      ui = build_ui(
        T::NestedTemplates,
        thing: alice
      )

      layout = ui.dom.one("div.layout")
      card = layout.one("div.card")
      body = card.one("div.card-body")
      assert_equal(
        "Inside Nested Card",
        body.one("p").content
      )
    end

    def test_template__explicit_main_slot
      ui = build_ui(T::ExplicitMain, thing: alice)

      card = ui.dom.one("div.card")
      body = card.one("div.card-body")
      assert_equal(
        "Explicit Main Content",
        body.one("p").content
      )
    end

    def test_template__mixed_slots
      ui = build_ui(T::MixedSlots, thing: alice)

      card = ui.dom.one("div.card")
      assert_equal(

        "Mixed",

        card
          .one("div.card-header")
          .one("h1")
          .content

      )
      assert_equal(

        "Implicit Main",

        card
          .one("div.card-body")
          .one("p")
          .content

      )
      assert(
        card.one("div.card-footer").one("button", content: "Action")
      )
    end

    def test_template__renders_entity_from_within_template
      ui = build_ui(
        T::EntityInTemplate,
        thing: alice
      )

      wrapper = ui.dom.one("div.avatar-wrapper")
      assert_equal(
        "Alice",
        wrapper.one("span.avatar-name").content
      )
    end
  end
end
