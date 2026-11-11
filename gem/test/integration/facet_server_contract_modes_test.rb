# frozen_string_literal: true

require_relative("../test_helper")
require(
  "fixtures/server_contract_modes_facets"
)

# Characterization of UiSimulator construction options and validation modes
# (supplements test/facet_contract_test.rb).
module Interfacets
  class FacetServerContractModesTest < InterfacetsTest
    def ui(**)
      bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(

        bus:,
        paths: { "/m" => Test::ServerContractModes::ModesFacet }

      )
      Test::UiSimulator.new(bus:, router:, **)
    end

    def test_strict_mode__raises_for_component_without_contract
      sim = ui(
        contract_path: "test/fixtures/components.yml"
      )
      assert_raises(MissingComponentContractError) { sim.visit("/m") }
    end

    def test_permissive_mode__renders_component_without_contract
      sim = ui(
        contract_path: "test/fixtures/components.yml",
        validation: :permissive
      )
      sim.visit("/m")
      assert_equal(

        "foo",

        sim
          .dom
          .one("UnknownWidget")
          .props
          .keys
          .first

      )
      assert_equal(

        "modes",

        sim
          .dom
          .one("h1")
          .content

      )
    end

    def test_without_contract_path__nothing_is_validated
      sim = ui
      sim.visit("/m")
      assert_equal(

        "bar",

        sim
          .dom
          .one("UnknownWidget")
          .attribute("foo")

      )
    end

    def test_warn_mode__renders_and_warns_once
      Test::ValidationEngine.warned_components.clear
      sim = ui(
        contract_path: "test/fixtures/components.yml",
        validation: :warn
      )
      _, err = capture_io { sim.visit("/m") }
      assert_match(
        /Missing component contract for: UnknownWidget/,
        err
      )
      assert_equal(

        "modes",

        sim
          .dom
          .one("h1")
          .content

      )
    end

    def test_simulator_type__unknown_is_rejected
      bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: []
      )
      router = Server::BasicRouter.new(bus:, paths: {})
      error = assert_raises(ArgumentError) {
        Test::UiSimulator.new(bus:, router:, type: :bogus)
      }
      assert_match(
        /type: :bogus not allowed/,
        error.message
      )
    end
  end
end
