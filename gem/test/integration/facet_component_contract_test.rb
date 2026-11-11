# frozen_string_literal: true

require_relative("support/facet_ui_harness")
require(
  "fixtures/component_contract_facets"
)
require("tmpdir")

module Interfacets
  # Custom components and the `components.yml` contract as enforced in tests
  # (inventory rows B3, B4, K3). Contracts are written to a temp dir per test and
  # handed to the UiSimulator via `contract_path:`.
  class FacetComponentContractTest < InterfacetsTest
    include(FacetUiHarness)

    C = Test::ComponentContract

    CONTRACT = <<~YAML
      definitions:
        style:
          type: object
          properties:
            color: { type: string }

      TextField:
        props:
          label: { type: string }
          value: { type: string }
          disabled: { type: boolean }
          style: { $ref: "#/definitions/style" }
          onChange:
            is_event: true
            payload:
              type: object
              required: [value]
              properties:
                value: { type: string }
          onFocus:
            is_event: true
            payload: { type: object }

      NoProps:
        js: { path: "./NoProps" }

      NoEvents:
        props:
          label: { type: string }

      button:
        props:
          onClick:
            is_event: true
            payload:
              type: object
              required: [x]
              properties:
                x: { type: integer }

      span:
        props:
          id: { type: string }
    YAML

    def with_contract(yaml = CONTRACT)
      Dir.mktmpdir do |dir|
        path = File.join(dir, "components.yml")
        File.write(path, yaml)
        yield(path)
      end
    end

    def test_custom_component__renders_with_props_children_and_callbacks_without_a_contract
      ui = build_ui(C::CustomComponentWithCallback)

      field = ui.dom.one("TextField")
      assert_equal(
        "TextField",
        field.component_name
      )
      assert_equal(
        "Name",
        field.attribute("label")
      )
      assert_equal("child", field.content)

      field.trigger(
        "onChange",
        { "value" => "bob" }
      )
      assert_equal(

        [{ "value" => "bob" }].to_json,

        ui
          .dom
          .one("#received")
          .content

      )
    end

    def test_valid_props__pass_contract_validation
      with_contract do |path|
        ui = build_ui(
          C::ValidProps,
          contract_path: path
        )

        assert_equal(

          "Name",

          ui
            .dom
            .one("TextField")
            .attribute("label")

        )
      end
    end

    def test_prop_of_wrong_type__fails_with_validation_error
      with_contract do |path|
        error = assert_raises(Interfacets::ValidationError) {
          build_ui(
            C::LabelNumber,
            contract_path: path
          )
        }
        assert_includes(
          error.message,
          "Validation failed for properties for TextField"
        )
        assert_includes(error.message, "/label")
      end
    end

    def test_undeclared_prop__fails_because_extra_properties_are_forbidden
      with_contract do |path|
        error = assert_raises(Interfacets::ValidationError) {
          build_ui(
            C::BogusProp,
            contract_path: path
          )
        }
        assert_includes(error.message, "/bogus")
      end
    end

    def test_shared_definitions__can_be_referenced_from_props
      with_contract do |path|
        error = assert_raises(Interfacets::ValidationError) {
          build_ui(
            C::BadStyleColor,
            contract_path: path
          )
        }
        assert_includes(error.message, "/style/color")
      end
    end

    def test_standard_elements_without_a_contract_entry__are_not_validated
      with_contract do |path|
        ui = build_ui(
          C::FreeStandardElements,
          contract_path: path
        )
        assert_equal(

          "free",

          ui
            .dom
            .one("div")
            .content

        )
      end
    end

    def test_standard_elements_with_a_props_schema__are_validated
      with_contract do |path|
        assert_raises(Interfacets::ValidationError) do
          build_ui(
            C::SpanWithBadId,
            contract_path: path
          )
        end
      end
    end

    def test_custom_component_missing_from_registry__raises_in_strict_mode
      with_contract do |path|
        error = assert_raises(
          Interfacets::MissingComponentContractError
        ) {
          build_ui(
            C::UnknownComponent,
            contract_path: path
          )
        }
        assert_equal(
          "Missing component contract for: Unknown",
          error.message
        )
      end
    end

    def test_permissive_mode__allows_components_missing_from_registry
      with_contract do |path|
        ui = build_ui(
          C::UnknownComponent,
          contract_path: path,
          validation: :permissive
        )
        assert_equal(

          1,

          ui
            .dom
            .one("Unknown")
            .attribute("a")

        )
      end
    end

    def test_warn_mode__allows_missing_components_and_warns_once_per_component
      Test::ValidationEngine.reset_warnings!
      with_contract do |path|
        _out, err = capture_io {
          ui = build_ui(
            C::UnknownComponentWithRerender,
            contract_path: path,
            validation: :warn
          )
          ui
            .dom
            .one("button")
            .trigger("onClick", { "x" => 1 })
          ui
            .dom
            .one("button")
            .trigger("onClick", { "x" => 1 })
          assert_equal(

            1,

            ui
              .dom
              .all("Unknown")
              .size

          )
        }
        assert_equal(
          1,
          err.scan(
            "Warning: Missing component contract for: Unknown"
          ).size
        )
      end
    ensure
      Test::ValidationEngine.reset_warnings!
    end

    def test_validation_mode__unknown_is_rejected
      with_contract do |path|
        assert_raises(ArgumentError) do
          build_ui(
            C::UnknownComponent,
            contract_path: path,
            validation: :sloppy
          )
        end
      end
    end

    def test_custom_component__must_declare_a_props_schema
      with_contract do |path|
        error = assert_raises(Interfacets::ValidationError) {
          build_ui(
            C::NoPropsComponent,
            contract_path: path
          )
        }
        assert_equal(
          "Missing props schema for custom component: NoProps",
          error.message
        )
      end
    end

    def test_contract_path__no_validation_happens_without_one
      ui = build_ui(C::LabelAndJunk)
      assert_equal(

        42,

        ui
          .dom
          .one("TextField")
          .attribute("label")

      )
    end

    def test_contract_file__empty_disables_validation
      with_contract("") do |path|
        ui = build_ui(
          C::LabelNumber,
          contract_path: path
        )
        assert_equal(

          42,

          ui
            .dom
            .one("TextField")
            .attribute("label")

        )
      end
    end

    def test_event_payload__valid_reaches_the_handler
      with_contract do |path|
        ui = build_ui(
          C::TextFieldRecordingChange,
          contract_path: path
        )

        ui
          .dom
          .one("TextField")
          .trigger(
            "onChange",
            { "value" => "typed" }
          )
        assert_equal(

          [{ "value" => "typed" }].to_json,

          ui
            .dom
            .one("#received")
            .content

        )
      end
    end

    def test_event_payload__invalid_fails_and_does_not_reach_the_handler
      with_contract do |path|
        ui = build_ui(
          C::TextFieldRecordingChange,
          contract_path: path
        )

        error = assert_raises(Interfacets::ValidationError) {
          ui
            .dom
            .one("TextField")
            .trigger(
              "onChange",
              { "wrong" => "payload" }
            )
        }
        assert_includes(
          error.message,
          "Validation failed for event 'onChange' for TextField"
        )
        assert_equal(

          "[]",

          ui
            .dom
            .one("#received")
            .content

        )

        assert_raises(Interfacets::ValidationError) do
          ui
            .dom
            .one("TextField")
            .trigger("onChange", { "value" => 5 })
        end
        assert_equal(

          "[]",

          ui
            .dom
            .one("#received")
            .content

        )
      end
    end

    def test_event_validation__applies_to_standard_elements_that_declare_a_payload
      with_contract do |path|
        ui = build_ui(
          C::ButtonRecordingClick,
          contract_path: path
        )

        assert_raises(Interfacets::ValidationError) do
          ui
            .dom
            .one("button")
            .trigger("onClick", {})
        end
        ui
          .dom
          .one("button")
          .trigger("onClick", { "x" => 1 })
        assert_equal(

          [{ "x" => 1 }].to_json,

          ui
            .dom
            .one("#received")
            .content

        )
      end
    end

    def test_custom_component_event__without_schema_fails
      with_contract do |path|
        ui = build_ui(
          C::NoEventsAndTextField,
          contract_path: path
        )

        # NoEvents has props but no declared event
        error = assert_raises(Interfacets::ValidationError) {
          ui
            .dom
            .one("NoEvents")
            .trigger("onClick", {})
        }
        assert_equal(

          "Missing event schema for 'onClick' in custom component: NoEvents",
          error.message

        )
      end
    end

    def test_event_payload_objects__forbid_undeclared_keys_by_default
      with_contract do |path|
        ui = build_ui(
          C::TextFieldWithFocus,
          contract_path: path
        )

        ui
          .dom
          .one("TextField")
          .trigger("onFocus", {})

        # INTENDED (documented in tutorial 6): `onFocus` declares `payload: {type: object}` with no
        # properties; the validator adds additionalProperties: false to the top-level payload schema
        # unless it states otherwise, so undeclared keys are rejected.
        error = assert_raises(Interfacets::ValidationError) {
          ui
            .dom
            .one("TextField")
            .trigger("onFocus", { "anything" => 1 })
        }
        assert_includes(error.message, "/anything")
      end
    end

    def test_events_on_standard_elements_without_a_declared_schema__are_not_validated
      with_contract do |path|
        ui = build_ui(
          C::InputRecordingChange,
          contract_path: path
        )
        ui
          .dom
          .one("input")
          .trigger("onChange", "free text")
        assert_equal(

          ["free text"].to_json,

          ui
            .dom
            .one("#received")
            .content

        )
      end
    end

    def test_triggering__an_event_that_is_not_rendered_raises
      ui = build_ui(C::PlainButton)
      error = assert_raises(RuntimeError) {
        ui
          .dom
          .one("button")
          .trigger("onClick")
      }
      assert_equal(
        "No event handler registered for: onClick",
        error.message
      )
    end

    # DOCS MISMATCH: docs/tutorial/6-testing.md shows a contract as
    #   TextField: { props: { type: object, required: [label], properties: {...} }, events: {...} }
    # but the engine reads `props` as a flat map of prop name => schema
    # (docs/tutorial/1-rendering.md and 7-configuring.md format) and has no notion of a top-level
    # `events:` key.
    def test_tutorial_6_style_contract__is_not_what_the_engine_reads
      yaml = <<~YAML
        TextField:
          props:
            type: object
            required: [label]
            properties:
              label: { type: string }
          events:
            onChange:
              type: object
      YAML

      with_contract(yaml) do |path|
        # `label` is not a declared prop name in the flat-map reading, so it is rejected.
        error = assert_raises(Interfacets::ValidationError) {
          build_ui(C::LabelX, contract_path: path)
        }
        assert_includes(error.message, "/label")
      end
    end

    EVENT_PROPS = <<~YAML
      Dialog:
        props:
          onClose:
            is_event: true
            payload: { type: object }
          onPick:
            is_event: true
            payload:
              type: object
              required: [id]
              properties:
                id: { type: integer }
    YAML

    def test_prop_declared_as_event__must_be_given_a_handler
      with_contract(EVENT_PROPS) do |path|
        error = assert_raises(Interfacets::ValidationError) {
          build_ui(
            C::DialogWithBadOnClose,
            contract_path: path
          )
        }
        assert_includes(error.message, "/onClose")
        assert_includes(
          error.message,
          "missing 'type' or 'payload'"
        )

        ui = build_ui(
          C::DialogWithOnClose,
          contract_path: path
        )
        assert_equal(

          "interfacets:react-dom:action",
          ui
            .dom
            .one("Dialog")
            .attribute("onClose")
            .fetch("type")

        )
      end
    end

    def test_event_prop_payload_schema__is_checked_when_the_event_fires_not_at_render
      with_contract(EVENT_PROPS) do |path|
        ui = build_ui(
          C::DialogWithPick,
          contract_path: path
        )
        error = assert_raises(Interfacets::ValidationError) {
          ui
            .dom
            .one("Dialog")
            .trigger(
              "onPick",
              { "id" => "not an integer" }
            )
        }
        assert_includes(error.message, "/id")
      end
    end

    def test_contract__may_reference_an_external_schema_file
      Dir.mktmpdir do |dir|
        File.write(

          File.join(dir, "components.yml"),
          "Widget:\n  schema: widget.yml\n  props:\n    a: { type: integer }\n"

        )
        File.write(
          File.join(dir, "widget.yml"),
          "props:\n  type: object\n"
        )
        ui = build_ui(
          C::WidgetWithA,
          contract_path: File.join(dir, "components.yml")
        )
        assert_equal(

          1,

          ui
            .dom
            .one("Widget")
            .attribute("a")

        )
      end
    end

    def test_contract_referencing_a_missing_schema_file__raises
      Dir.mktmpdir do |dir|
        File.write(
          File.join(dir, "components.yml"),
          "Widget:\n  schema: nope.yml\n"
        )
        error = assert_raises(Errno::ENOENT) {
          build_ui(
            C::BareWidget,
            contract_path: File.join(dir, "components.yml")
          )
        }
        assert_match(
          /Schema file not found for component 'Widget'/,
          error.message
        )
      end
    end

    def test_contract_with_invalid_yaml__raises_a_parse_error
      with_contract("Widget: [unclosed") do |path|
        error = assert_raises(Interfacets::Error) {
          build_ui(
            C::BareWidget,
            contract_path: path
          )
        }
        assert_match(
          /Failed to parse component registry at/,
          error.message
        )
      end
    end

    def test_contract_with_invalid_schema_file__raises_a_parse_error
      Dir.mktmpdir do |dir|
        File.write(
          File.join(dir, "components.yml"),
          "Widget:\n  schema: bad.yml\n"
        )
        File.write(
          File.join(dir, "bad.yml"),
          "props: [unclosed"
        )
        error = assert_raises(Interfacets::Error) {
          build_ui(
            C::BareWidget,
            contract_path: File.join(dir, "components.yml")
          )
        }
        assert_match(
          /Failed to parse schema file for component 'Widget'/,
          error.message
        )
      end
    end

    def test_missing_contract_file__means_no_validation
      ui = build_ui(
        C::AnythingComponent,
        contract_path: "/nonexistent/components.yml"
      )
      assert_equal(

        1,

        ui
          .dom
          .one("Anything")
          .attribute("a")

      )
    end
  end
end
