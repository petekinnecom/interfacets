# frozen_string_literal: true

require_relative("./test_helper")
require("fixtures/contract_facets")

module Interfacets
  class FacetContractTest < InterfacetsTest
    Person = Test::ContractFacets::Person
    ContractTestFacet = Test::ContractFacets::ContractTestFacet

    def setup
      super

      @db = {
        "valid" => Person.new("valid", "Valid Label"),
        # name is 123, but TextField expects string
        "invalid_props" => Person.new("invalid_props", 123),
        "missing_contract" => Person.new(
          "missing_contract",
          "trigger_missing"
        ),
      }
      ContractTestFacet.db = @db

      @server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("fixtures", __dir__)],
      )

      @router = Server::BasicRouter.new(
        bus: @server_bus,
        paths: { "/person" => ContractTestFacet }
      )

      @contract_path = "test/fixtures/components.yml"
    end



    def test_integration__valid_render
      ui = Test::UiSimulator.new(
        bus: @server_bus,
        router: @router,
        contract_path: @contract_path
      )

      ui.visit("/person/valid")
      assert_equal(

        "Valid Label",

        ui
          .dom
          .one("TextField")
          .attribute("label")

      )
    end

    def test_integration__standard_tag_without_contract_passes
      ui = Test::UiSimulator.new(
        bus: @server_bus,
        router: @router,
        contract_path: @contract_path
      )

      # 'valid' person rendering should now include h1 without error
      ui.visit("/person/valid")
      assert_equal(

        "Valid Label",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_integration__invalid_props_raises_error
      ui = Test::UiSimulator.new(
        bus: @server_bus,
        router: @router,
        contract_path: @contract_path
      )

      # TextField requires label to be a string, but we provide 123
      error = assert_raises(Interfacets::ValidationError) {
        ui.visit("/person/invalid_props")
      }

      assert_match(
        /Validation failed for properties for TextField/,
        error.message
      )
      assert_match(/label/, error.message)
    end

    def test_integration__missing_contract_raises_error
      ui = Test::UiSimulator.new(
        bus: @server_bus,
        router: @router,
        contract_path: @contract_path
      )

      error = assert_raises(
        Interfacets::MissingComponentContractError
      ) {
        ui.visit("/person/missing_contract")
      }

      assert_match(
        /Missing component contract for: UnknownComponent/,
        error.message
      )
    end

    def test_integration__invalid_event_trigger_raises_error
      ui = Test::UiSimulator.new(
        bus: @server_bus,
        router: @router,
        contract_path: @contract_path
      )

      ui.visit("/person/valid")
      text_field = ui.dom.one("TextField")

      # TextField onChange requires 'value' string in components.yml
      error = assert_raises(Interfacets::ValidationError) {
        text_field.trigger(
          "onChange",
          { not_value: "bad" }
        )
      }

      assert_match(
        /Validation failed for event 'onChange' for TextField/,
        error.message
      )
    end

    def test_integration__valid_event_trigger
      ui = Test::UiSimulator.new(
        bus: @server_bus,
        router: @router,
        contract_path: @contract_path
      )

      ui.visit("/person/valid")
      text_field = ui.dom.one("TextField")

      # Should not raise.
      # Note: triggering this calls person.name = "new label" which then re-renders.
      # If we used 123 here it would fail during the re-render.
      # The InlineBus automatically flushes responses and updates the DOM.
      text_field.trigger(
        "onChange",
        { value: "new label" }
      )

      # Verify it re-rendered with new label
      # Note: text_field is now stale, we must re-fetch from ui.dom
      new_text_field = ui.dom.one("TextField")
      assert_equal(
        "new label",
        new_text_field.attribute("label")
      )
      assert_equal(
        "new label",
        @db.fetch("valid").name
      )
    end
  end
end
