# frozen_string_literal: true

require_relative("../test_helper")

require("logger")
require("fixtures/mount_facets")

module Interfacets
  class FacetMountTest < InterfacetsTest

    M = Test::Mount

    def setup
      super
      M.persons = [
        M::Person.new(id: 1, name: "pete"),
        M::Person.new(id: 2, name: "repeat"),
      ]
    end

    def test_mount__data_flow
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)],
      )

      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: {
          "/list" => M::ListFacet
        }
      )

      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router,
      )

      ui.visit("/list")
      h1s = (
        ui
          .dom
          .all("h1")
          .map(&:content)
      )
      assert_equal(["People List"], h1s)

      name_divs = (
        ui
          .dom
          .all("div")
          .map(&:content)
      )
      assert_equal(
        ["Sir/Madam pete", "Sir/Madam repeat"],
        name_divs
      )
    end
  end
end
