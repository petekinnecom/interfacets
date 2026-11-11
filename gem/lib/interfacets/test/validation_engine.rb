# frozen_string_literal: true

require("json_schemer")
require("yaml")

module Interfacets
  module Test
    class ValidationEngine
      MODES = %i[strict warn permissive]

      @warned_components = Set.new

      def self.warned_components
        @warned_components
      end

      def self.reset_warnings!
        warned_components.clear
      end

      def self.new(registry = ComponentRegistry.load, validation_mode: :strict)
        raise(
          ArgumentError.new(
            "Unknown validation_mode: #{validation_mode.inspect} (expected one of #{MODES.inspect})"
          )
        ) unless MODES.include?(validation_mode)

        super
      end

      attr_reader(:registry, :validation_mode)
      def initialize(registry, validation_mode:)
        @registry = registry
        @validation_mode = validation_mode
      end

      def active?
        registry.contracts.any?
      end

      def validate_props(component_name, props)
        return unless active?

        contract = registry.find_component(component_name)
        is_standard = standard_element?(component_name)

        props_config = contract&.dig("props")

        if is_standard
          return unless props_config
        else
          return unless contract_exists?(component_name)

          raise(
            ValidationError.new(
              "Missing props schema for custom component: #{component_name}"
            )
          ) unless props_config
        end

        schema = { "type" => "object", "properties" => props_config }
        validate!(
          schema,
          props,
          "properties for #{component_name}"
        )
      end

      def validate_event(component_name, event_name, payload)
        return unless active?

        contract = registry.find_component(component_name)
        is_standard = standard_element?(component_name)

        event_config = contract&.dig("props", event_name.to_s)

        if is_standard
          return unless event_config
        else
          return unless contract_exists?(component_name)

          raise(
            ValidationError.new(
              "Missing events schema for custom component: #{component_name}"
            )
          ) unless contract.key?("props")
          raise(
            ValidationError.new(
              "Missing event schema for '#{event_name}' in custom component: #{component_name}"
            )
          ) unless event_config
        end

        schema = event_config.is_a?(Hash) ? (event_config["payload"] || {}) : {}

        validate!(
          schema,
          payload,
          "event '#{event_name}' for #{component_name}"
        )
      end

      private

      def standard_element?(component_name)
        @standard_elements ||= (
          begin
          yaml_path = File.expand_path(
            "standard_elements.yml",
            __dir__
          )
          Set.new(
            YAML.load_file(yaml_path).map(&:to_s)
          )
        end
        )
        @standard_elements.include?(component_name.to_s)
      end

      def contract_exists?(component_name)
        contract = registry.find_component(component_name)
        return true if contract

        case validation_mode
        when :strict
          raise(
            MissingComponentContractError.new(
              "Missing component contract for: #{component_name}"
            )
          )
        when :warn
          first_time = (
            self
              .class
              .warned_components
              .add?(component_name)
          )
          warn(
            "Warning: Missing component contract for: #{component_name}"
          ) if first_time
          false
        when :permissive
          false
        end
      end

      def validate!(schema, data, context)
        full_schema = schema.dup
        if full_schema["type"] == "object" && !full_schema.key?("additionalProperties")
          full_schema["additionalProperties"] = false
        end
        full_schema["definitions"] = registry.definitions if registry.definitions.any?

        schemer = JSONSchemer.schema(

          full_schema,

          keywords: {
                    "is_event" => lambda do |instance, keyword_value, pointer|
                      return true unless keyword_value
                      if instance.is_a?(Hash) && instance.key?("type") && instance.key?("payload")
                        true
                      else
                        [false, "missing 'type' or 'payload'"]
                      end
                    end
                  }

        )

        errors = schemer.validate(data).to_a

        return if errors.empty?

        message = "Validation failed for #{context}:\n"
        errors.each do |error|
          message += "  - #{error['data_pointer']}: #{error['type']} #{error['details']}\n"
        end

        raise(ValidationError.new(message))
      end
    end
  end
end
