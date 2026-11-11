# frozen_string_literal: true

require("test_helper")
require("yaml")

module Interfacets
  module Test
    class ComponentRegistryTest < Minitest::Test
      def setup
        @fixtures_path = File.expand_path("fixtures", __dir__)
      end

      def test_contracts__loads_external_schema_successfully
        config_path = File.join(
          @fixtures_path,
          "test_external_config.yml"
        )
        config = {
          "TextField" => {
            "schema" => "TextField.yml",
            "js" => { "path" => "./components/TextField" }
          }
        }
        File.write(config_path, config.to_yaml)

        begin
          registry = Interfacets::Test::ComponentRegistry.new(config_path)
          schema = registry.contracts["TextField"]["schema"]

          assert_kind_of(Hash, schema)
          assert_equal(
            "object",
            schema.dig("props", "type")
          )
        ensure
          FileUtils.rm_f(config_path)
        end
      end

      def test_contracts__loads_relative_schema_from_subdirectory
        config_path = File.join(
          @fixtures_path,
          "test_sub_config.yml"
        )
        config = {
          "Button" => {
            "schema" => "contracts/Button.yml"
          }
        }
        File.write(config_path, config.to_yaml)

        begin
          registry = Interfacets::Test::ComponentRegistry.new(config_path)
          schema = registry.contracts["Button"]["schema"]

          assert_kind_of(Hash, schema)
          assert_equal(
            "object",
            schema.dig("props", "type")
          )
        ensure
          FileUtils.rm_f(config_path)
        end
      end

      def test_contracts__raises_error_for_missing_schema_file
        config_path = File.join(
          @fixtures_path,
          "test_missing_config.yml"
        )
        config = {
          "Missing" => {
            "schema" => "non_existent.yml"
          }
        }
        File.write(config_path, config.to_yaml)

        begin
          error = assert_raises(Errno::ENOENT) {
            Interfacets::Test::ComponentRegistry.new(config_path)
          }
          assert_match(
            /Schema file not found for component 'Missing'/,
            error.message
          )
          assert_match(
            /non_existent.yml/,
            error.message
          )
        ensure
          FileUtils.rm_f(config_path)
        end
      end

      def test_contracts__raises_error_for_invalid_yaml_schema
        config_path = File.join(
          @fixtures_path,
          "test_invalid_config.yml"
        )
        invalid_yaml_path = File.join(@fixtures_path, "invalid.yml")
        File.write(
          invalid_yaml_path,
          "props: [unclosed bracket"
        )

        config = {
          "Invalid" => {
            "schema" => "invalid.yml"
          }
        }
        File.write(config_path, config.to_yaml)

        begin
          error = assert_raises(Interfacets::Error) {
            Interfacets::Test::ComponentRegistry.new(config_path)
          }
          assert_match(
            /Failed to parse schema file for component 'Invalid'/,
            error.message
          )
        ensure
          FileUtils.rm_f(config_path)
          FileUtils.rm_f(invalid_yaml_path)
        end
      end

      def test_schema_cache__ensures_shared_object_identity
        config_path = File.join(
          @fixtures_path,
          "test_cache_config.yml"
        )
        config = {
          "Button1" => { "schema" => "contracts/Button.yml" },
          "Button2" => { "schema" => "contracts/Button.yml" }
        }
        File.write(config_path, config.to_yaml)

        begin
          registry = Interfacets::Test::ComponentRegistry.new(config_path)
          schema_a = registry.contracts["Button1"]["schema"]
          schema_b = registry.contracts["Button2"]["schema"]

          assert_same(schema_a, schema_b)
        ensure
          FileUtils.rm_f(config_path)
        end
      end
    end
  end
end
