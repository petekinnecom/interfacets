# frozen_string_literal: true

require_relative("support/facet_ui_harness")
require(
  "fixtures/tutorial_contract_facets"
)
require("tmpdir")
require(
  "interfacets/component_registry"
)

module Interfacets
  # NOTE: the component contract YAML shown in docs/tutorial/6-testing.md is not the format
  # the Ruby ValidationEngine or the JS registry generator read.
  class FacetTutorialContractPinnedTest < InterfacetsTest
    include(FacetUiHarness)

    T = Test::TutorialContract

    TUTORIAL_YAML = <<~YAML
      definitions:
        style:
          type: object
          properties:
            color: { type: string }

      TextField:
        props:
          type: object
          required: [label]
          properties:
            label: { type: string }
            style: { $ref: "#/definitions/style" }
        events:
          onChange:
            type: object
            required: [value]
            properties:
              value: { type: string }
    YAML

    def with_tutorial_contract
      Dir.mktmpdir do |dir|
        path = File.join(dir, "components.yml")
        File.write(path, TUTORIAL_YAML)
        yield(path)
      end
    end

    # NOTE: CURRENT BEHAVIOR (possible bug): with the tutorial YAML the engine treats
    # `type`, `required` and `properties` as prop names, so a valid label is rejected as "schema".
    def test_tutorial_props_format__rejects_a_valid_label
      with_tutorial_contract do |path|
        error = assert_raises(Interfacets::ValidationError) {
          build_ui(
            T::LabelledTextField,
            contract_path: path
          )
        }
        assert_includes(
          error.message,
          "Validation failed for properties for TextField"
        )
        assert_includes(
          error.message,
          "/label: schema"
        )
      end
    end

    # NOTE: CURRENT BEHAVIOR (possible bug): the tutorial's schema-level `required:
    # [label]` is never seen, so a TextField without the label passes.
    def test_tutorial_required_list__is_never_enforced
      with_tutorial_contract do |path|
        ui = build_ui(
          T::BareTextField,
          contract_path: path
        )
        assert_equal(

          "TextField",

          ui
            .dom
            .one("TextField")
            .component_name

        )
      end
    end

    # NOTE: CURRENT BEHAVIOR (possible bug): the tutorial's top-level `events:` map is
    # ignored; events are read from props, so triggering onChange has no schema.
    def test_tutorial_events_map__is_ignored
      with_tutorial_contract do |path|
        ui = build_ui(
          T::BareTextField,
          contract_path: path
        )
        error = assert_raises(Interfacets::ValidationError) {
          ui
            .dom
            .one("TextField")
            .trigger("onChange", { "value" => "a" })
        }
        assert_equal(

          "Missing event schema for 'onChange' in custom component: TextField",
          error.message

        )
      end
    end

    # NOTE: CURRENT BEHAVIOR (possible bug): build-time Ruby generator (the one justified
    # non-facet test; there is no facet to drive it) rejects the tutorial YAML outright.
    def test_registry_generator__rejects_the_tutorial_format
      with_tutorial_contract do |path|
        out = File.join(
          File.dirname(path),
          "registry.js"
        )
        error = assert_raises(StandardError) {
          Interfacets::ComponentRegistry.new(config_path: path).write_client_registry(path: out)
        }
        assert_includes(
          error.message,
          "Validation failed:"
        )
        assert_includes(
          error.message,
          "/TextField/props/type: object"
        )
        assert_includes(
          error.message,
          "/TextField/props/required: object"
        )
      end
    end
  end
end
