# frozen_string_literal: true

require_relative("../test_helper")
require("tmpdir")
require("yaml")
require("ostruct")
require(
  "fixtures/validation_engine_facets"
)

module Interfacets
  # The test-time component contract validation engine
  # (lib/interfacets/test/validation_engine.rb) as observed through
  # UiSimulator: rendering a facet, or triggering an event on the simulated
  # DOM, raises when it violates the component contracts.
  class FacetValidationEngineTest < InterfacetsTest
    WidgetFacet = Test::ValidationEngineFacets::WidgetFacet

    CONTRACTS = {
      "Card" => {
        "props" => {
          "title" => { "type" => "string" },
          "size" => { "enum" => %w[sm lg] },
          "onPick" => {
            "is_event" => true,
            "payload" => {
              "type" => "object",
              "required" => ["id"],
              "properties" => { "id" => { "type" => "integer" } },
            },
          },
        },
      },
      "NoProps" => {},
      "PropsOnlyNoEvent" => { "props" => { "label" => { "type" => "string" } } },
      "button" => {
        "props" => {
          "type" => { "enum" => %w[submit button] },
          "onClick" => { "is_event" => true, "payload" => { "type" => "object" } },
        },
      },
    }

    def setup
      super
      Test::ValidationEngine.reset_warnings!
      @dir = Dir.mktmpdir("interfacets-contracts")
      @contract_path = File.join(@dir, "components.yml")
      File.write(
        @contract_path,
        CONTRACTS.to_yaml
      )
    end

    def teardown
      FileUtils.remove_entry(@dir) if @dir && File.exist?(@dir)
      super
    end

    def simulator(contract_path: @contract_path, **)
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/w" => WidgetFacet }
      )
      Test::UiSimulator.new(
        bus: server_bus,
        router: router,
        contract_path:,
        **
      )
    end

    def render(plan, **)
      Test::ValidationEngineFacets.plan = plan
      ui = simulator(**)
      ui.visit("/w/1")
      ui
    end


    def test_valid_props__render_normally
      ui = render("card_valid")
      assert_equal(

        "Hi",

        ui
          .dom
          .one("Card")
          .attribute("title")

      )
    end

    def test_standard_element__without_a_contract_is_unchecked
      ui = render("div_plain")
      assert_equal(

        "hello",

        ui
          .dom
          .one("div")
          .content

      )
    end

    def test_standard_element__with_contract_but_no_props_schema_is_unchecked
      File.write(
        @contract_path,
        CONTRACTS.merge("section" => {}).to_yaml
      )
      ui = render("section_plain")
      assert_equal(

        "x",

        ui
          .dom
          .one("section")
          .content

      )
    end

    def test_no_contract_path__disables_the_engine
      ui = render(
        "mystery_title",
        contract_path: nil
      )
      assert_equal(

        123,

        ui
          .dom
          .one("Mystery")
          .attribute("title")

      )
    end

    def test_missing_contract_file__disables_the_engine
      ui = render(
        "mystery_title",
        contract_path: File.join(@dir, "nope.yml")
      )
      assert(ui.dom.one("Mystery"))
    end


    def test_prop_type__wrong_type_raises
      error = assert_raises(Interfacets::ValidationError) {
        render("card_wrong_type")
      }
      assert_match(
        /Validation failed for properties for Card/,
        error.message
      )
      assert_match(%r{/title}, error.message)
    end

    def test_enum__violation_raises
      error = assert_raises(Interfacets::ValidationError) {
        render("card_enum")
      }
      assert_match(
        /Validation failed for properties for Card/,
        error.message
      )
    end

    def test_unknown_prop__raises_because_additional_properties_are_forbidden
      error = assert_raises(Interfacets::ValidationError) {
        render("card_bogus")
      }
      assert_match(/bogus/, error.message)
    end

    def test_standard_element__with_a_props_schema_is_checked
      error = assert_raises(Interfacets::ValidationError) {
        render("button_reset")
      }
      assert_match(
        /Validation failed for properties for button/,
        error.message
      )
    end

    def test_custom_component__with_contract_but_without_props_schema_raises
      error = assert_raises(Interfacets::ValidationError) {
        render("no_props")
      }
      assert_match(
        /Missing props schema for custom component: NoProps/,
        error.message
      )
    end


    def test_strict_mode__raises_for_custom_component_without_contract
      error = assert_raises(
        Interfacets::MissingComponentContractError
      ) {
        render("mystery")
      }
      assert_match(
        /Missing component contract for: Mystery/,
        error.message
      )
    end

    def test_warn_mode__warns_once_per_component_and_keeps_rendering
      Test::ValidationEngineFacets.plan = "mystery"
      ui = nil
      _out, err = capture_io {
        ui = simulator(validation: :warn)
        ui.visit("/w/1")
        ui.visit("/w/1")
      }
      assert_equal(
        1,
        err.scan(
          "Warning: Missing component contract for: Mystery"
        ).size
      )
      assert(ui.dom.one("Mystery"))
    end

    def test_permissive_mode__is_silent_but_still_checks_registered_components
      _out, err = capture_io {
        render(
          "mystery",
          validation: :permissive
        )
      }
      assert_empty(err)

      assert_raises(Interfacets::ValidationError) do
        render(
          "card_wrong_type",
          validation: :permissive
        )
      end
    end

    def test_validation_mode__unknown_raises_argument_error_on_construction
      # even a fully-contracted facet is rejected: the mode is checked up front
      error = assert_raises(ArgumentError) {
        render(
          "card_title_only",
          validation: :bogus
        )
      }
      assert_match(
        /Unknown validation_mode/,
        error.message
      )
    end


    def test_event_payload__valid_triggers_the_handler
      ui = render("card_pick")
      assert_equal(

        "false",

        ui
          .dom
          .one("#state")
          .content
          .to_s

      )
      ui
        .dom
        .one("Card")
        .trigger("onPick", { "id" => 7 })
      assert_equal(

        "picked",

        ui
          .dom
          .one("#state")
          .content

      )
    end

    def test_event_payload__invalid_raises_before_the_handler_runs
      ui = render("card_pick")
      error = assert_raises(Interfacets::ValidationError) {
        ui
          .dom
          .one("Card")
          .trigger("onPick", { "id" => "seven" })
      }
      assert_match(
        /Validation failed for event 'onPick' for Card/,
        error.message
      )
      assert_equal(

        "false",

        ui
          .dom
          .one("#state")
          .content
          .to_s

      )
    end

    def test_event__without_schema_on_custom_component_raises
      ui = render("card_no_event_schema")
      error = assert_raises(Interfacets::ValidationError) {
        ui
          .dom
          .one("Card")
          .trigger("onMissing", {})
      }
      assert_match(
        /Missing event schema for 'onMissing' in custom component: Card/,
        error.message
      )
    end

    def test_event_prop__must_be_an_event_object
      error = assert_raises(Interfacets::ValidationError) {
        render("card_event_string")
      }
      assert_match(
        /Validation failed for properties for Card/,
        error.message
      )
    end

    def test_event__on_standard_element_without_event_schema_is_unchecked
      ui = render("div_click")
      assert_equal(

        "false",

        ui
          .dom
          .one("#state")
          .content
          .to_s

      )
      ui
        .dom
        .one("div")
        .trigger(
          "onClick",
          { "anything" => "goes" }
        )
      assert_equal(

        "true",

        ui
          .dom
          .one("#state")
          .content
          .to_s

      )
    end

    def test_event__on_standard_element_with_schema_passes_for_valid_payload
      ui = render("button_click")
      assert_equal(

        "false",

        ui
          .dom
          .one("#state")
          .content
          .to_s

      )
      ui
        .dom
        .one("button")
        .trigger("onClick")
      assert_equal(

        "true",

        ui
          .dom
          .one("#state")
          .content
          .to_s

      )
    end
  end
end
