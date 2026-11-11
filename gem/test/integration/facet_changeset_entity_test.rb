# frozen_string_literal: true

require_relative("../test_helper")
require_relative(
  "../fixtures/changeset_profile_facet"
)

module Interfacets
  # Dirty tracking on entities (changed?, changeset API, revert!) observed
  # through a rendered facet.
  class FacetChangesetEntityTest < InterfacetsTest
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
        ["a", "b"],
        Address.new("London", "N1"),
        [Phone.new("p1", "home", "111"), Phone.new("p2", "work", "222"),
          Phone.new("p3", "cell", "333")],
      )
      ProfileFacet.db = { "1" => @record }
      @ui = build_simulator
      @ui.visit("/profiles/1")
    end

    def build_simulator
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/profiles" => ProfileFacet }
      )
      Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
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

    def test_entity__pristine_is_not_changed
      assert_equal("false", text("changed"))
      assert_equal("false", text("changed-name"))
      assert_equal("false", text("changed-email"))
      assert_equal(
        "false",
        text("changed-address")
      )
      assert_equal(
        "false",
        text("changed-phones")
      )
      assert_equal("false", text("cs-any"))
      assert_equal("true", text("cs-empty"))
    end

    def test_changed__reflects_edits_overall_and_per_attribute
      click("Rename")

      assert_equal(
        "Renamed|ada@example.com",
        text("values")
      )
      assert_equal("true", text("changed"))
      assert_equal("true", text("changed-name"))
      assert_equal("false", text("changed-email"))
      assert_equal("true", text("cs-any"))
      assert_equal("false", text("cs-empty"))
      assert_equal(
        "true",
        text("cs-changed-name")
      )
    end

    def test_changed__is_false_for_unknown_names
      click("Rename")
      assert_equal(
        "false",
        text("changed-unknown")
      )
    end

    def test_changed__setting_the_original_value_back_clears_it
      click("Rename")
      assert_equal("true", text("changed"))

      click("Rename Back")

      assert_equal(
        "Ada|ada@example.com",
        text("values")
      )
      assert_equal("false", text("changed"))
      assert_equal("false", text("changed-name"))
    end

    def test_changed__compares_by_value_for_array_accessors
      click("Change Tags")
      assert_equal("true", text("changed"))
      assert_equal(
        "[\"a\", \"b\"]",
        text("orig-tags")
      )
    end

    def test_array_accessor__in_place_mutation_does_not_alter_the_baseline
      click("Mutate Tags In Place")

      # the baseline is a deep copy, so in-place mutation is detected
      assert_equal(
        "[\"a\", \"b\"]",
        text("orig-tags")
      )
      assert_equal("true", text("changed"))
      assert_equal("tags", text("attrs"))
    end

    def test_original_and_server_value__return_the_baseline
      click("Rename")
      click("Change Email")

      assert_equal("\"Ada\"", text("orig-name"))
      assert_equal(
        "\"ada@example.com\"",
        text("server-email")
      )
    end

    def test_attributes__lists_changed_accessors_and_matches_symbols_and_strings
      assert_equal("", text("attrs"))
      assert_equal(
        "false",
        text("attrs-incl-sym")
      )

      click("Rename")
      click("Change Email")

      assert_equal("email,name", text("attrs"))
      assert_equal("true", text("attrs-incl-sym"))
      assert_equal("true", text("attrs-incl-str"))
      assert_equal(
        "false",
        text("attrs-incl-nil")
      )
    end

    def test_attributes__excludes_associations
      click("Add Phone")
      click("Edit City")

      assert_equal("", text("attrs"))
      assert_equal("true", text("changed"))
    end

    def test_diff__maps_changed_attributes_to_from_to_pairs
      assert_equal("", text("diff-keys"))
      assert_empty(@ui.dom.all("#diff-name-keys"))

      click("Rename")
      click("Change Email")

      assert_equal(
        "email,name",
        text("diff-keys")
      )
      assert_equal(
        "Ada>Renamed",
        text("diff-name-keys")
      )
      assert_equal(
        "Ada>Renamed",
        text("diff-name-idx")
      )
      assert_equal(
        "Ada>Renamed",
        text("diff-name-destructure")
      )
      assert_equal(
        "true",
        text("diff-name-eq-array")
      )
    end

    def test_diff__keys_are_indifferent_between_strings_and_symbols
      click("Rename")

      assert_equal("true", text("diff-key-sym"))
      assert_equal("true", text("diff-key-str"))
      assert_equal("false", text("diff-has-key"))
      assert_equal("nil", text("diff-missing"))
    end

    def test_diff__includes_array_accessors
      click("Change Tags")
      assert_equal(
        "[[\"a\", \"b\"], [\"a\", \"b\", \"c\"]]",
        text("diff-tags")
      )
    end

    def test_changeset_revert__single_attribute
      click("Rename")
      click("Change Email")

      click("Revert Name Changeset")

      assert_equal(
        "Ada|new@example.com",
        text("values")
      )
      assert_equal("true", text("changed"))
      assert_equal("false", text("changed-name"))
      assert_equal("true", text("changed-email"))
    end

    def test_changeset_revert__all
      click("Rename")
      click("Change Email")
      click("Edit City")
      click("Add Phone")
      click("Change Tags")

      click("Revert All Changeset")

      assert_equal(
        "Ada|ada@example.com",
        text("values")
      )
      assert_equal(
        "London|N1",
        text("addr-values")
      )
      assert_equal(
        "home:111,work:222,cell:333",
        text("phones")
      )
      assert_equal("false", text("changed"))
    end

    def test_changeset_revert__unknown_name_is_a_noop
      click("Rename")
      click("Revert Unknown")
      assert_equal(
        "Renamed|ada@example.com",
        text("values")
      )
    end

    def test_entity_revert__single_attribute_and_all
      click("Rename")
      click("Change Email")

      click("Revert Name Entity")
      assert_equal(
        "Ada|new@example.com",
        text("values")
      )

      click("Rename")
      click("Revert All Entity")
      assert_equal(
        "Ada|ada@example.com",
        text("values")
      )
      assert_equal("false", text("changed"))
    end

    def test_checkpoint__makes_current_values_the_new_baseline
      click("Rename")
      click("Checkpoint")

      assert_equal("false", text("changed"))
      assert_equal(
        "\"Renamed\"",
        text("orig-name")
      )

      click("Revert All Changeset")
      assert_equal(
        "Renamed|ada@example.com",
        text("values")
      )
    end

    def test_server_action__completion_resets_the_baseline
      click("Rename")
      click("Change Email")
      click("Edit City")
      click("Edit First Phone")
      assert_equal("true", text("changed"))

      click("Save")

      assert_equal("false", text("changed"))
      assert_equal(
        "\"Renamed\"",
        text("orig-name")
      )
      assert_equal("false", text("addr-changed"))
      assert_equal(
        "false",
        text("phones-changed")
      )
      assert_equal(

        "edited,222,333",

        @ui
          .dom
          .one("#phones")
          .content
          .gsub(/\w+:/, "")

      )
    end

    def test_reference__editing_marks_parent_and_reference_changed
      assert_equal("false", text("addr-changed"))

      click("Edit City")

      assert_equal(
        "Paris|N1",
        text("addr-values")
      )
      assert_equal("true", text("addr-changed"))
      assert_equal(
        "true",
        text("addr-changed-city")
      )
      assert_equal(
        "false",
        text("addr-changed-zip")
      )
      assert_equal(
        "true",
        text("changed-address")
      )
      assert_equal("true", text("changed"))
      # attribute-level tracking of the parent is unaffected
      assert_equal("false", text("changed-name"))
    end

    def test_reference_revert__from_the_child_whole_and_single_attribute
      click("Edit City")
      click("Edit Zip")

      click("Revert City")
      assert_equal(
        "London|75001",
        text("addr-values")
      )
      assert_equal(
        "true",
        text("changed-address")
      )

      click("Revert Address")
      assert_equal(
        "London|N1",
        text("addr-values")
      )
      assert_equal(
        "false",
        text("changed-address")
      )
      assert_equal("false", text("changed"))
    end

    def test_reference_revert__from_the_parent
      click("Edit City")
      click("Revert Address From Parent")

      assert_equal(
        "London|N1",
        text("addr-values")
      )
      assert_equal("false", text("changed"))
    end

    def test_reference__clearing_is_a_change_and_revert_restores_it
      click("Clear Address")

      assert_equal("none", text("addr-values"))
      assert_equal(
        "true",
        text("changed-address")
      )
      assert_equal("true", text("changed"))
      # the original reference is still reachable through the changeset
      assert_equal(
        "\"London\"",
        text("orig-addr-city")
      )

      click("Revert Address From Parent")
      assert_equal(
        "London|N1",
        text("addr-values")
      )
      assert_equal("false", text("changed"))
    end

    def test_whole_revert__restores_a_cleared_reference
      click("Clear Address")
      click("Revert All Changeset")

      assert_equal(
        "London|N1",
        text("addr-values")
      )
      assert_equal("false", text("changed"))
    end

    def test_reference__building_after_clearing_is_a_change
      click("Clear Address")
      click("Build Address")

      assert_equal("Built|0", text("addr-values"))
      assert_equal(
        "true",
        text("changed-address")
      )
    end
  end
end
