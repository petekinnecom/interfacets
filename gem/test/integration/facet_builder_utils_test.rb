# frozen_string_literal: true

require_relative("support/facet_ui_harness")
require(
  "fixtures/builder_utils_facets"
)

module Interfacets
  # Behavior of Shared::Utils helpers that is reachable by facet authors (inventory row L1).
  # Only the helpers that library code actually calls are covered:
  #   permissive_exec (event handler arity), blank? (presence/allow_blank validation, pubsub
  #   topics), deep_dup (changeset baselines). See report for the unused helpers.
  class FacetBuilderUtilsTest < InterfacetsTest
    include(FacetUiHarness)

    U = Test::PermissiveExec

    def test_handlers__with_and_without_parameters_are_both_accepted
      ui = build_ui(
        U::HandlerArity,
        thing: Test::Things.thing(tags: [])
      )

      ui
        .dom
        .one("button", content: "none")
        .trigger("onClick", "ignored")
      ui
        .dom
        .one("button", content: "one")
        .trigger("onClick", "payload")
      ui
        .dom
        .one("button", content: "proc")
        .trigger("onClick", "ignored")
      ui
        .dom
        .one("button", content: "proc-arg")
        .trigger("onClick", "p")
      ui
        .dom
        .one("button", content: "splat")
        .trigger("onClick", "s")

      assert_equal(

        ':none|"payload"|:proc|[:proc, "p"]|["s"]',

        ui
          .dom
          .one("#seen")
          .content

      )
    end

    def test_handlers__run_against_the_entity_so_entity_methods_are_in_scope
      ui = build_ui(U::EntityScopedCallback)

      ui
        .dom
        .one("button")
        .trigger("onClick")
      ui
        .timers
        .first
        .notify
      assert_equal(

        "timed",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_presence_validation__treats_nil_empty_and_whitespace_as_blank_but_not_false_or_numbers
      ui = build_ui(U::PresenceValidation)

      error_for = lambda do |label|
        ui
          .dom
          .one("button", content: label)
          .trigger("onClick")
        ui
          .dom
          .one("span")
          .content
      end

      blank = "can't be blank"
      assert_equal(blank, error_for.("nil"))
      assert_equal(blank, error_for.("empty"))
      assert_equal(blank, error_for.("spaces"))
      assert_equal("", error_for.("text"))
      assert_equal("", error_for.("zero"))
      # `false` counts as blank (same as ActiveSupport), so presence rejects it.
      assert_equal(blank, error_for.("false"))
      assert_equal("", error_for.("true"))
      assert_equal(
        blank,
        error_for.("empty-array")
      )
      assert_equal("", error_for.("array"))
      assert_equal(
        blank,
        error_for.("empty-hash")
      )
      assert_equal("", error_for.("hash"))
    end

    def test_allow_blank__skips_other_rules_for_blank_values
      ui = build_ui(U::AllowBlank)

      messages = ["ok", "no", "", "  "].to_h { |v|
        ui
          .dom
          .one("button", content: "v:#{v}")
          .trigger("onClick")
        [v, ui
              .dom
              .one("span")
              .content]
      }

      assert_equal("", messages["ok"])
      assert_equal("is invalid", messages["no"])
      assert_equal("", messages[""])
      assert_equal("", messages["  "])
    end

    def test_nested_values__in_place_mutation_is_detected_and_revertable
      ui = build_ui(

        U::DeepDup,
        thing: Test::Things.thing(
          name: "n",
          tags: ["a"],
          meta: { "k" => ["v"] }
        )

      )

      assert_equal(

        "clean",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "a|{\"k\":[\"v\"]}",

        ui
          .dom
          .one("div")
          .content

      )

      ui
        .dom
        .one("button", content: "push")
        .trigger("onClick")
      assert_equal(

        "dirty",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "a,b|{\"k\":[\"v\"]}",

        ui
          .dom
          .one("div")
          .content

      )

      ui
        .dom
        .one("button", content: "revert")
        .trigger("onClick")
      assert_equal(

        "clean",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "a|{\"k\":[\"v\"]}",

        ui
          .dom
          .one("div")
          .content

      )

      ui
        .dom
        .one("button", content: "deep")
        .trigger("onClick")
      assert_equal(

        "dirty",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "a|{\"k\":[\"v\",\"w\"]}",

        ui
          .dom
          .one("div")
          .content

      )

      ui
        .dom
        .one("button", content: "revert")
        .trigger("onClick")
      assert_equal(

        "clean",

        ui
          .dom
          .one("span")
          .content

      )
      assert_equal(

        "a|{\"k\":[\"v\"]}",

        ui
          .dom
          .one("div")
          .content

      )
    end
  end
end
