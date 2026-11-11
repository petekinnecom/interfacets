# frozen_string_literal: true

require_relative("../test_helper")
require(
  "fixtures/association_reference_facets"
)

module Interfacets
  # Inventory C9: creating/removing a reference from the client and how the
  # server applies the incoming attributes (the "attribute handling" table in
  # docs/tutorial/2-collections-and-associations.md), driven through a
  # simulated browser that clicks buttons and saves.
  class FacetAssociationReferenceTest < InterfacetsTest
    AR = Test::AssociationReference
    Address = AR::Address
    Person = AR::Person
    UuidAddress = AR::UuidAddress
    PersonFacet = AR::PersonFacet
    UuidPersonFacet = AR::UuidPersonFacet
    ArgBuilderPersonFacet = AR::ArgBuilderPersonFacet

    def ui_for(facet)
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/people" => facet }
      )
      @ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      @ui.visit("/people/1")
      @ui
    end

    def setup
      super
      PersonFacet.log = []
    end

    def visit(record)
      PersonFacet.record = record
      ui_for(PersonFacet)
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def address_text
      @ui
        .dom
        .one("span")
        .content
    end

    def test_reference__server_nil_with_incoming_attributes_builds_then_sets
      record = Person.new(1, "Ann", nil)
      visit(record)
      assert_equal("no address", address_text)

      click("Add Address With City")
      assert_equal(
        "address:nil:Built",
        address_text
      )
      assert_empty(
        PersonFacet.log,
        "nothing reaches the server before save"
      )
      assert_nil(record.address)

      click("Save")

      assert_equal(
        [:build, [:set, nil]],
        PersonFacet.log
      )
      assert_equal(
        Address.new(nil, "Built"),
        record.address
      )
      assert_equal(
        "address:nil:Built",
        address_text
      )
    end

    def test_reference__server_value_same_id_updates_the_existing_object_in_place
      existing = Address.new(12, "Portland")
      record = Person.new(1, "Ann", existing)
      visit(record)
      assert_equal(
        "address:12:Portland",
        address_text
      )

      click("Edit City")
      click("Save")

      assert_same(existing, record.address)
      assert_equal("Edited", existing.city)
      assert_equal(
        "address:12:Edited",
        address_text
      )
      # The builder is skipped when the identifiers match, but the setter is
      # still invoked with the existing, mutated object.
      assert_equal([[:set, 12]], PersonFacet.log)
    end

    def test_reference__server_value_different_id_builds_a_replacement_object
      existing = Address.new(12, "Portland")
      record = Person.new(1, "Ann", existing)
      visit(record)

      click("Change Address Id")
      click("Save")

      # the persisted object keeps its identity and its id
      assert_equal(12, existing.id)
      assert_equal("Portland", existing.city)
      # a new object is built, gets the incoming attributes, and is set
      refute_same(existing, record.address)
      assert_equal(
        Address.new(99, "Portland"),
        record.address
      )
      assert_equal(
        "address:99:Portland",
        address_text
      )
      assert_equal(
        [:build, [:set, 99]],
        PersonFacet.log
      )
    end

    def test_reference__custom_identifier_detects_a_different_record
      existing = UuidAddress.new("a", "Portland")
      record = Person.new(1, "Ann", existing)
      UuidPersonFacet.record = record
      UuidPersonFacet.log = []
      ui_for(UuidPersonFacet)

      click("Change Uuid")
      click("Save")

      assert_equal("a", existing.uuid)
      refute_same(existing, record.address)
      assert_equal(
        UuidAddress.new("b", "Portland"),
        record.address
      )
      assert_equal([:build], UuidPersonFacet.log)
    end

    def test_reference__incoming_nil_attributes_sets_nil_on_the_server
      record = Person.new(
        1,
        "Ann",
        Address.new(12, "Portland")
      )
      visit(record)

      click("Remove Address")
      assert_equal("no address", address_text)
      click("Save")

      assert_equal([[:set, nil]], PersonFacet.log)
      assert_nil(record.address)
      assert_equal("no address", address_text)
    end

    def test_reference__server_nil_and_incoming_nil_sets_nil
      record = Person.new(1, "Ann", nil)
      visit(record)

      click("Remove Address")
      click("Save")

      assert_equal([[:set, nil]], PersonFacet.log)
      assert_nil(record.address)
    end

    def test_reference__client_can_remove_then_rebuild
      record = Person.new(
        1,
        "Ann",
        Address.new(12, "Portland")
      )
      visit(record)

      click("Remove Address")
      click("Add Address With City")
      assert_equal(
        "address:nil:Built",
        address_text
      )
      click("Save")

      assert_equal("Built", record.address.city)
      assert_equal(
        "address:nil:Built",
        address_text
      )
    end

    def test_reference_builder__with_an_argument_is_called_with_an_empty_attribute_hash
      record = Person.new(1, "Ann", nil)
      ArgBuilderPersonFacet.record = record
      ui_for(ArgBuilderPersonFacet)

      click("Add Address")
      click("Save")

      # the server builds an empty object, then merges the attributes into it
      assert_equal(
        {},
        ArgBuilderPersonFacet.received
      )
      assert_equal(
        Address.new(nil, "Built"),
        record.address
      )
    end
  end
end
