# frozen_string_literal: true

require_relative("../test_helper")
require(
  "fixtures/association_spec_validation_facets"
)

module Interfacets
  # Inventory C6: invalid association declarations are rejected when the facet
  # is loaded (the entity classes are built on first use, i.e. on visit), and
  # `mount(on_missing:)` is carried through to the mounted collection.
  class FacetAssociationSpecValidationTest < InterfacetsTest
    ASV = Test::AssociationSpecValidation

    def visit(facet, path = "/things")
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { path => facet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      ui.visit("#{path}/1")
      ui
    end

    def test_association_type__unknown_is_rejected
      facet = ASV::BadTypeFacet

      err = assert_raises(ArgumentError) { visit(facet) }
      assert_equal(
        "invalid association type: :bogus",
        err.message
      )
    end

    def test_association__without_a_type_raises_when_read
      err = assert_raises(RuntimeError) { visit(ASV::UntypedFacet) }
      assert_match(
        /Type was never set for association .*rows/,
        err.message
      )
    end

    def test_association__cannot_change_from_reference_to_collection
      facet = ASV::ReferenceToCollectionFacet

      err = assert_raises(ArgumentError) { visit(facet) }
      assert_equal(
        "invalid association cannot change type",
        err.message
      )
    end

    def test_association__cannot_change_from_collection_to_reference
      facet = ASV::CollectionToReferenceFacet

      err = assert_raises(ArgumentError) { visit(facet) }
      assert_equal(
        "invalid association cannot change type",
        err.message
      )
    end

    def test_association__redeclaring_with_the_same_type_extends_it
      facet = ASV::RedeclaredFacet

      ui = visit(facet)

      assert_equal(

        ["7:seven"],

        ui
          .dom
          .all("div")
          .map(&:content)

      )
    end

    def test_association_type__may_be_given_as_a_string
      facet = ASV::StringTypeFacet

      ui = visit(facet)

      assert_equal(

        "ok",

        ui
          .dom
          .one("p")
          .content

      )
      assert_equal(

        ["7:seven"],

        ui
          .dom
          .all("div")
          .map(&:content)

      )
    end
  end
end
