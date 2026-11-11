# frozen_string_literal: true

require_relative("../test_helper")
require_relative(
  "../fixtures/changeset_profile_facet"
)

module Interfacets
  # Collection dirty tracking and revert as seen from the owning entity
  # (changed?(:phones), changeset.original(:phones), changeset.revert!(:phones)).
  class FacetChangesetCollectionTest < InterfacetsTest
    Profile = Interfacets::Test::ProfileRecord
    Address = Interfacets::Test::ProfileAddressRecord
    Phone = Interfacets::Test::ProfilePhoneRecord
    ProfileFacet = Interfacets::Test::ChangesetProfileFacet

    def setup
      super
      @record = Profile.new(
        "1",
        "Ada",
        "ada@example.com",
        [],
        Address.new("London", "N1"),
        [Phone.new("p1", "home", "111"), Phone.new("p2", "work", "222"),
          Phone.new("p3", "cell", "333")],
      )
      ProfileFacet.db = { "1" => @record }
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/profiles" => ProfileFacet }
      )
      @ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      @ui.visit("/profiles/1")
    end

    def click(label)
      @ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def text(id)
      @ui
        .dom
        .one("##{id}")
        .content
    end

    def assert_phones_pristine
      assert_equal(
        "home:111,work:222,cell:333",
        text("phones")
      )
      assert_equal(
        "false",
        text("phones-changed")
      )
      assert_equal(
        "false",
        text("changed-phones")
      )
      assert_equal("false", text("phones-any"))
      assert_equal(
        "false",
        text("phones-cs-changed")
      )
      assert_equal("true", text("phones-empty"))
      assert_equal(
        "false",
        text("phones-order-changed")
      )
      assert_equal("false", text("changed"))
    end

    def test_collection__pristine_reports_no_changes
      assert_phones_pristine
      assert_equal(
        "[\"111\", \"222\", \"333\"]",
        text("orig-phones")
      )
    end

    def test_collection_item__editing_flows_up_to_the_owner
      click("Edit Last Phone")

      assert_equal("true", text("phones-changed"))
      assert_equal("true", text("changed-phones"))
      assert_equal("true", text("changed"))
      assert_equal("true", text("phones-any"))
      assert_equal(
        "true",
        text("phones-cs-changed")
      )
      assert_equal("false", text("phones-empty"))
      assert_equal(
        "[\"edited-last\"]",
        text("phones-modified")
      )
      assert_equal("[]", text("phones-added"))
      assert_equal("[]", text("phones-removed"))
      assert_equal(
        "false",
        text("phones-order-changed")
      )
      # Intended (B1-06): changeset.original(:phones) baselines membership and
      # order only; it holds the same live item objects, so it shows the edited value.
      assert_equal(
        "[\"111\", \"222\", \"edited-last\"]",
        text("orig-phones")
      )
    end

    def test_collection__adding_removing_and_reordering_are_reported
      click("Add Phone")
      assert_equal(
        "[\"999\"]",
        text("phones-added")
      )
      assert_equal("true", text("changed-phones"))

      click("Remove First Phone")
      assert_equal(
        "[\"111\"]",
        text("phones-removed")
      )
      assert_equal(
        "work:222,cell:333,new:999",
        text("phones")
      )
      assert_equal(
        "true",
        text("phones-order-changed")
      )
    end

    def test_collection__rotating_items_reports_order_only
      click("Rotate Phones")

      assert_equal(
        "work:222,cell:333,home:111",
        text("phones")
      )
      assert_equal(
        "true",
        text("phones-order-changed")
      )
      assert_equal("[]", text("phones-added"))
      assert_equal("[]", text("phones-removed"))
      assert_equal("[]", text("phones-modified"))
      assert_equal("true", text("changed-phones"))
    end

    def test_collection__reverting_via_each_route_restores_all_three_kinds_of_change
      ["Revert Phones", "Revert Phones Changeset", "Revert Phones From Parent",
        "Revert All Changeset"].each do |route|
          click("Edit First Phone")
          click("Add Phone")
          click("Remove Last Phone")
          click("Reverse Phones")
          assert_equal(
            "true",
            text("changed-phones"),
            route
          )

          click(route)

          assert_phones_pristine
        end
    end

    def test_entity_revert__also_reverts_the_collection
      click("Remove First Phone")
      click("Revert All Entity")

      assert_phones_pristine
    end

    def test_collection_revert__leaves_other_changes_alone
      click("Rename")
      click("Add Phone")

      click("Revert Phones")

      assert_equal(
        "Renamed|ada@example.com",
        text("values")
      )
      assert_equal("true", text("changed"))
      assert_equal(
        "false",
        text("changed-phones")
      )
    end

    def test_attribute_revert__leaves_collection_changes_alone
      click("Rename")
      click("Add Phone")

      click("Revert Name Changeset")

      assert_equal(
        "Ada|ada@example.com",
        text("values")
      )
      assert_equal("true", text("changed-phones"))
    end
  end
end
