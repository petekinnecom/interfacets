# frozen_string_literal: true

require_relative("../test_helper")
require("ostruct")
require(
  "fixtures/validation_errors_api_facets"
)

module Interfacets
  # The `errors` object that views and actions use, plus server-origin errors
  # and merge_record_errors with the different record error shapes.
  class FacetValidationErrorsApiTest < InterfacetsTest
    ErrorsFacet = Test::ValidationErrorsApi::ErrorsFacet

    def setup
      super
      Test::ValidationErrorsApi.record = OpenStruct.new(

        name: "",

        email: "",

        scenario: nil,
        saved: false

      )
    end

    def new_ui(scenario: nil, name: "")
      Test::ValidationErrorsApi.record.scenario = scenario
      Test::ValidationErrorsApi.record.name = name
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/e" => ErrorsFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      ui.visit("/e/1")
      ui
    end

    def text(ui, id)
      ui
        .dom
        .one("##{id}")
        .content
        .to_s
    end

    def click(ui, label)
      ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    def test_errors__clean_form_reports_none
      ui = new_ui
      assert_equal("true", text(ui, "empty"))
      assert_equal("0", text(ui, "count"))
      assert_equal("{}", text(ui, "to-h"))
      assert_equal("false", text(ui, "any"))
      assert_equal(
        "false",
        text(ui, "include-name")
      )
      assert_equal("", text(ui, "full"))
      assert_equal("nil", text(ui, "if-changed"))
    end

    def test_errors__query_and_formatting_helpers
      ui = new_ui(scenario: "base")
      assert_equal("false", text(ui, "empty"))
      assert_equal("2", text(ui, "count"))
      assert_equal("2", text(ui, "size"))
      assert_equal(
        "{base: [\"whole form is off\"], email: [\"is weird\"]}",
        text(ui, "to-h")
      )
      assert_equal(
        "whole form is off|Email is weird",
        text(ui, "full")
      )
      assert_equal(
        "base=whole form is off|email=is weird",
        text(ui, "each")
      )
      assert_equal("true", text(ui, "any"))
      assert_equal("true", text(ui, "key-email"))
      assert_equal("false", text(ui, "any-name"))
      assert_equal(
        "false",
        text(ui, "include-name")
      )
    end

    def test_errors__deduplicates_identical_messages_on_one_attribute
      ui = new_ui(scenario: "duplicates")
      assert_equal("1", text(ui, "count"))
      assert_equal(
        "twice",
        text(ui, "full-name").sub(/\AName /, "")
      )
    end

    def test_symbol_error_type__uses_default_message
      ui = new_ui(scenario: "symbols")
      assert_equal(
        [
          "can't be blank",
          "is too short (minimum is 9)",
          "is not included in the list",
          "is reserved",
          "doesn't match Email",
          "is invalid",
        ],
        text(ui, "to-h")[/\[(.*)\]/m, 1].scan(/"((?:[^"\\]|\\.)*)"/).flatten,
      )
      assert_equal(
        "blank/client|too_short/client|inclusion/client|exclusion/client|" \
        "confirmation/client|invalid/client",
        text(ui, "for-name"),
      )
    end

    def test_unknown_symbol_error_type__raises
      # Under NODO the client-side ArgumentError is re-raised wrapped, so match on the message.
      error = assert_raises(StandardError) { new_ui(scenario: "unknown_type") }
      assert_includes(
        error.message,
        ":something_unknown"
      )
    end

    def test_unknown_symbol_error_type__is_allowed_with_a_message
      ui = new_ui(
        scenario: "unknown_type_with_message"
      )
      assert_equal(
        "something_unknown/client|invalid/client",
        text(ui, "for-name")
      )
    end

    def test_client_error__hidden_until_changed_then_visible
      ui = new_ui(scenario: "duplicates")
      assert_equal("", text(ui, "visible"))
      assert_equal("nil", text(ui, "if-changed"))

      ui
        .dom
        .one("#name-input")
        .trigger("onChange", "x")
      assert_equal("twice", text(ui, "visible"))
      assert_equal(
        "[\"twice\"]",
        text(ui, "if-changed")
      )
      assert_equal("twice", text(ui, "client"))
    end

    def test_server_error__visible_immediately_and_survives_revalidation
      ui = new_ui(name: "bob")
      click(ui, "server_error")
      assert_equal(
        "already taken",
        text(ui, "visible")
      )
      assert_equal(
        "already taken",
        text(ui, "server")
      )
      assert_equal("", text(ui, "client"))
      # re-rendering (which calls validate) keeps it while the value is unchanged
      assert_equal(
        "already taken",
        text(ui, "visible")
      )
      assert_equal(
        "name=already taken",
        text(ui, "each")
      )
    end

    def test_server_error__dropped_when_value_changes
      ui = new_ui(name: "bob")
      click(ui, "server_error")
      assert_equal(
        "already taken",
        text(ui, "visible")
      )

      ui
        .dom
        .one("#name-input")
        .trigger("onChange", "alice")
      assert_equal("", text(ui, "visible"))
      assert_equal("{}", text(ui, "to-h"))
      assert_equal("", text(ui, "server"))

      # changing back does not resurrect it: it was discarded by validate
      ui
        .dom
        .one("#name-input")
        .trigger("onChange", "bob")
      assert_equal("{}", text(ui, "to-h"))
    end

    # visible_error? re-checks the captured value because handlers can read visibility after an
    # edit and before the next validate (which is what drops the stale error on the render path).
    def test_stale_server_error__hidden_when_read_between_edit_and_validate
      ui = new_ui(name: "bob")
      click(ui, "probe_visibility")
      assert_equal(
        "true/false",
        text(ui, "probe")
      )
    end

    def test_delete__removes_all_errors_of_an_attribute
      ui = new_ui(name: "bob")
      click(ui, "server_error")
      assert_equal("1", text(ui, "count"))

      click(ui, "delete_name")
      assert_equal("0", text(ui, "count"))
      assert_equal(
        "false",
        text(ui, "include-name")
      )
    end

    def assert_server_errors(ui, name_msgs, email_msgs)
      assert_equal(name_msgs, text(ui, "visible"))
      assert_equal(
        (name_msgs.split("|").map { "name=#{_1}" } + email_msgs.split("|").map {
          "email=#{_1}"
        }).join("|"),
        text(ui, "each"),
      )
    end

    def test_merge_record_errors__from_hash
      ui = new_ui
      click(ui, "save_hash")
      assert_server_errors(
        ui,
        "bad one|bad two",
        "bad mail"
      )
    end

    def test_merge_record_errors__from_attribute_value_pairs
      ui = new_ui
      click(ui, "save_pairs")
      assert_server_errors(ui, "pair bad", "pair mail")
    end

    def test_merge_record_errors__from_error_objects
      ui = new_ui
      click(ui, "save_objects")
      assert_equal(
        "object bad",
        text(ui, "visible")
      )
      assert_equal(
        "object bad",
        text(ui, "server")
      )
    end

    def test_merge_record_errors__from_to_h_only_object
      ui = new_ui
      click(ui, "save_to_h")
      assert_equal(
        "to_h bad",
        text(ui, "visible")
      )
    end

    def test_merge_record_errors__from_to_hash_only_object
      ui = new_ui
      click(ui, "save_to_hash_only")
      assert_equal(
        "hash only bad",
        text(ui, "visible")
      )
    end

    # CURRENT BEHAVIOR: a server-origin error with the same message as an
    # existing client error replaces it (the origin flips to server).
    def test_server_error__replaces_identical_client_error
      ui = new_ui(
        scenario: "server_replaces_client"
      )
      assert_equal("1", text(ui, "count"))
      assert_equal(
        "same/server",
        text(ui, "for-name").sub(/\A\w+\//, "same/")
      )
      assert_equal(
        "same",
        text(ui, "visible"),
        "now a server error: visible without edits"
      )
    end

    def test_merge_record_errors__with_nothing_to_merge_is_a_no_op
      ui = new_ui
      click(ui, "save_blank_record")
      assert(
        Test::ValidationErrorsApi.record.saved
      )
      assert_equal("{}", text(ui, "to-h"))
    end
  end
end
