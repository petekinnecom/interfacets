# frozen_string_literal: true

require_relative("../test_helper")
require("ostruct")
require(
  "fixtures/validation_breadth_facets"
)

module Interfacets
  # Characterization of every declarative validator, custom validators and
  # conditionals, driven through a facet and the simulated DOM.
  #
  # The view renders, for every field F:
  #   #F-input    - the input (onChange assigns the typed value)
  #   #F-all      - every error message on F, regardless of visibility, joined with "|"
  #   #F-visible  - only the messages the error-visibility rules allow, joined with "|"
  class FacetValidationBreadthTest < InterfacetsTest
    ValidatorsFacet = Test::ValidationBreadth::ValidatorsFacet

    def setup
      super
      Test::ValidationBreadth.record = OpenStruct.new(

        saved: false,

        flag: "adult",

        mode_a: "x",
        mode_b: "x"

      )
    end

    def new_ui
      server_bus = Server::Bus.new(

        root_url: "root_url",
        asset_paths: [File.expand_path("../fixtures", __dir__)]

      )
      router = Server::BasicRouter.new(
        bus: server_bus,
        paths: { "/forms" => ValidatorsFacet }
      )
      ui = Test::UiSimulator.new(
        bus: server_bus,
        router: router
      )
      ui.visit("/forms/1")
      ui
    end

    def set(ui, field, value)
      ui
        .dom
        .one("##{field}-input")
        .trigger("onChange", value)
    end

    def all_errors(ui, field)
      ui
        .dom
        .one("##{field}-all")
        .content
        .to_s
    end

    def visible_errors(ui, field)
      ui
        .dom
        .one("##{field}-visible")
        .content
        .to_s
    end

    def click(ui, label)
      ui
        .dom
        .one("button", content: label)
        .trigger("onClick")
    end

    # Table-driven helper: [[value, expected_messages_joined], ...]
    def check_table(ui, field, rows)
      rows.each do |value, expected|
        set(ui, field, value)
        assert_equal(
          expected,
          all_errors(ui, field),
          "#{field} = #{value.inspect}"
        )
      end
    end


    def test_length__minimum
      check_table(
        new_ui,
        :len_min,
        [
          ["ab", "is too short (minimum is 3)"],
          ["abc", ""],
          ["", "is too short (minimum is 3)"],
              ]
      )
    end

    def test_length__maximum
      check_table(
        new_ui,
        :len_max,
        [
          ["abcdef", "is too long (maximum is 5)"],
          ["abcde", ""],
              ]
      )
    end

    def test_length__is
      check_table(
        new_ui,
        :len_is,
        [
          ["abc", "is the wrong length (should be 4 characters)"],
          ["abcde", "is the wrong length (should be 4 characters)"],
          ["abcd", ""],
              ]
      )
    end

    def test_length__in_range_reports_nearest_bound
      check_table(
        new_ui,
        :len_in,
        [
          ["a", "is too short (minimum is 2)"],
          ["abcde", "is too long (maximum is 4)"],
          ["abc", ""],
              ]
      )
    end

    def test_length__custom_message
      check_table(
        new_ui,
        :len_msg,
        [["a", "tiny!"], ["abc", ""]]
      )
    end

    def test_length__nil_is_treated_as_zero_length
      ui = new_ui
      assert_equal(
        "is too short (minimum is 3)",
        all_errors(ui, :len_min)
      )
      assert_equal(
        "is the wrong length (should be 4 characters)",
        all_errors(ui, :len_is)
      )
      assert_equal("", all_errors(ui, :len_max))
    end


    def test_inclusion__with_hash_and_bare_array
      ui = new_ui
      check_table(
        ui,
        :color,
        [["blue", "is not included in the list"], ["red", ""]]
      )
      check_table(
        ui,
        :color_bare,
        [["blue", "is not included in the list"], ["green", ""]]
      )
    end

    def test_exclusion__default_and_custom_message
      ui = new_ui
      check_table(
        ui,
        :reserved,
        [["admin", "is reserved"], ["root", "is reserved"], ["bob", ""]]
      )
      check_table(
        ui,
        :reserved_msg,
        [["admin", "taken"], ["bob", ""]]
      )
    end


    def test_confirmation__default_attribute_is_case_sensitive
      ui = new_ui
      # confirmation nil => skipped (ActiveModel semantics)
      set(ui, :password, "secret")
      assert_equal("", all_errors(ui, :password))

      set(
        ui,
        :password_confirmation,
        "other"
      )
      assert_equal(
        "doesn't match Password confirmation",
        all_errors(ui, :password)
      )

      set(
        ui,
        :password_confirmation,
        "SECRET"
      )
      assert_equal(
        "doesn't match Password confirmation",
        all_errors(ui, :password)
      )

      set(
        ui,
        :password_confirmation,
        "secret"
      )
      assert_equal("", all_errors(ui, :password))
    end

    def test_confirmation__case_insensitive_with_custom_attribute
      ui = new_ui
      set(ui, :pin, "Abc")
      set(ui, :pin_again, "aBC")
      assert_equal("", all_errors(ui, :pin))

      set(ui, :pin_again, "xyz")
      assert_equal(
        "doesn't match Pin again",
        all_errors(ui, :pin)
      )
    end

    def test_confirmation__custom_message
      ui = new_ui
      set(ui, :pin_msg, "1234")
      set(ui, :pin_msg_again, "9999")
      assert_equal(
        "pins differ",
        all_errors(ui, :pin_msg)
      )
    end


    def test_numericality__comparisons
      ui = new_ui
      check_table(
        ui,
        :gt,
        [
          ["5", "must be greater than 5"], ["4", "must be greater than 5"], ["6", ""], ["5.5", ""],
              ]
      )
      check_table(
        ui,
        :gte,
        [["4", "must be greater than or equal to 5"], ["5", ""]]
      )
      check_table(
        ui,
        :lt,
        [["5", "must be less than 5"], ["6", "must be less than 5"], ["4", ""]]
      )
      check_table(
        ui,
        :lte,
        [["6", "must be less than or equal to 5"], ["5", ""]]
      )
      check_table(
        ui,
        :eq,
        [["4", "must be equal to 5"], ["5", ""], ["5.0", ""]]
      )
    end

    def test_numericality__type_errors
      ui = new_ui
      check_table(
        ui,
        :gt,
        [["abc", "is not a number"], ["", "is not a number"], [" 7 ", ""]]
      )
      check_table(
        ui,
        :int,
        [
          ["abc", "must be an integer"], ["1.5", "must be an integer"], ["12", ""],
              ]
      )
    end

    def test_numericality__custom_message_applies_to_type_and_comparison_errors
      check_table(
        new_ui,
        :num_msg,
        [["abc", "nope"], ["-1", "nope"], ["1", ""]]
      )
    end


    def test_allow_nil__skips_nil_but_not_empty_string
      ui = new_ui
      assert_equal("", all_errors(ui, :nil_ok))
      check_table(
        ui,
        :nil_ok,
        [["", "is too short (minimum is 3)"], ["abc", ""]]
      )
    end

    def test_allow_blank__skips_nil_and_empty_string
      ui = new_ui
      assert_equal("", all_errors(ui, :blank_ok))
      check_table(
        ui,
        :blank_ok,
        [["", ""], ["ab", "is too short (minimum is 3)"], ["abc", ""]]
      )
    end

    def test_allow_nil__with_presence_only_skips_nil
      ui = new_ui
      assert_equal("", all_errors(ui, :both_ok))
      check_table(
        ui,
        :both_ok,
        [["", "can't be blank"], ["x", ""]]
      )
    end


    # Order is the validator's internal order (presence, format, length, ...),
    # NOT the order the options were written in `validates`.
    def test_multiple_errors__accumulate_in_fixed_validator_order
      check_table(
        new_ui,
        :name,
        [
          ["", "can't be blank|is invalid|is too short (minimum is 3)"],
          ["AB", "is invalid|is too short (minimum is 3)"],
          ["abc", ""],
          ["ABC", "is invalid"],
              ]
      )
    end


    def test_if_and_unless__with_method_names
      ui = new_ui
      assert_equal("", all_errors(ui, :mode_a))
      assert_equal("", all_errors(ui, :mode_b))

      set(ui, :mode_a, "")
      set(ui, :mode_b, "")
      # flag != "on": `if: :flagged?` skips mode_a, `unless: :flagged?` runs mode_b
      assert_equal("", all_errors(ui, :mode_a))
      assert_equal(
        "can't be blank",
        all_errors(ui, :mode_b)
      )

      set(ui, :flag, "on")
      assert_equal(
        "can't be blank",
        all_errors(ui, :mode_a)
      )
      assert_equal("", all_errors(ui, :mode_b))
    end

    def test_if_and_unless__with_procs_arity_one_and_zero
      ui = new_ui
      # flag = "adult" initially: if-proc runs `adult`, unless-proc skips `minor_note`
      assert_equal(
        "can't be blank",
        all_errors(ui, :adult)
      )
      assert_equal(
        "",
        all_errors(ui, :minor_note)
      )

      set(ui, :flag, "child")
      assert_equal("", all_errors(ui, :adult))
      assert_equal(
        "can't be blank",
        all_errors(ui, :minor_note)
      )
    end

    # `on:` (validation contexts) is not supported, so declaring it raises
    # instead of being silently ignored.
    def test_on_option__raises_argument_error
      error = assert_raises(ArgumentError) {
        Class.new {
          include(
            Interfacets::Shared::Validations
          ); validates(
            :name,
            presence: true,
            on: :create
          )
        }
      }
      assert_match(/`on:`/, error.message)

      assert_raises(ArgumentError) do
        Class.new {
          include(
            Interfacets::Shared::Validations
          ); validate(on: :create) { nil }
        }
      end
    end


    def test_custom_validate__method_block_and_base_errors
      ui = new_ui
      assert_equal(
        "",
        all_errors(ui, :customized)
      )

      set(ui, :customized, "bad")
      assert_equal(
        "must not be bad",
        all_errors(ui, :customized)
      )

      set(ui, :customized, "blockbad")
      assert_equal(
        "block says no",
        all_errors(ui, :customized)
      )

      set(ui, :customized, "base")
      assert_equal(

        "base blew up",

        ui
          .dom
          .one("#base-all")
          .content

      )
      assert_equal(

        "false",

        ui
          .dom
          .one("#valid")
          .content

      )

      set(ui, :customized, "fine")
      assert_equal(

        "",

        ui
          .dom
          .one("#base-all")
          .content
          .to_s

      )
    end

    def test_custom_validate__method_honours_if_option
      ui = new_ui
      set(ui, :customized, "flagbase")
      # flag is "adult" => not flagged? => skipped
      assert_equal(

        "",

        ui
          .dom
          .one("#base-all")
          .content
          .to_s

      )

      set(ui, :flag, "on")
      assert_equal(

        "flag is on",

        ui
          .dom
          .one("#base-all")
          .content

      )
    end


    def test_error_visibility__requires_edit_touch_or_submit
      ui = new_ui
      assert_equal(
        "is too short (minimum is 3)",
        all_errors(ui, :len_min)
      )
      assert_equal(
        "",
        visible_errors(ui, :len_min),
        "pristine errors are hidden"
      )

      ui
        .dom
        .one("#len_min-input")
        .trigger("onBlur")
      assert_equal(
        "is too short (minimum is 3)",
        visible_errors(ui, :len_min)
      )
      assert_equal(
        "",
        visible_errors(ui, :len_is),
        "other fields still hidden"
      )

      set(ui, :len_is, "a")
      assert_equal(
        "is the wrong length (should be 4 characters)",
        visible_errors(ui, :len_is)
      )
    end

    def test_submitted__reveals_all_errors_and_reset_submission_hides_them
      ui = new_ui
      assert_equal(

        "false",

        ui
          .dom
          .one("#submitted")
          .content

      )
      assert_equal(
        "",
        visible_errors(ui, :len_is)
      )

      click(ui, "submit")
      assert_equal(

        "true",

        ui
          .dom
          .one("#submitted")
          .content

      )
      assert_equal(
        "is the wrong length (should be 4 characters)",
        visible_errors(ui, :len_is)
      )
      assert_equal(
        "is too short (minimum is 3)",
        visible_errors(ui, :len_min)
      )

      click(ui, "reset_submission")
      assert_equal(

        "false",

        ui
          .dom
          .one("#submitted")
          .content

      )
      assert_equal(
        "",
        visible_errors(ui, :len_is)
      )
    end

    def test_untouched__clears_all_or_only_named_fields
      ui = new_ui
      click(ui, "touch_all")
      assert_equal(
        "is too short (minimum is 3)",
        visible_errors(ui, :len_min)
      )
      assert_equal(
        "is the wrong length (should be 4 characters)",
        visible_errors(ui, :len_is)
      )

      click(ui, "untouched_two")
      assert_equal(
        "",
        visible_errors(ui, :len_min)
      )
      assert_equal(
        "is the wrong length (should be 4 characters)",
        visible_errors(ui, :len_is)
      )

      click(ui, "untouched_all")
      assert_equal(
        "",
        visible_errors(ui, :len_is)
      )
    end

    def test_revert__clears_touch_and_submission_state
      ui = new_ui
      click(ui, "submit")
      click(ui, "touch_all")
      assert_equal(

        "true",

        ui
          .dom
          .one("#submitted")
          .content

      )

      click(ui, "revert")
      assert_equal(

        "false",

        ui
          .dom
          .one("#submitted")
          .content

      )
      assert_equal(
        "",
        visible_errors(ui, :len_is)
      )
    end


    def test_server_action__is_blocked_while_invalid_and_runs_once_valid
      ui = new_ui
      click(ui, "save")
      refute(

        Test::ValidationBreadth.record.saved,
        "invalid entity must not reach the server action"

      )

      make_valid(ui)
      assert_equal(

        "true",

        ui
          .dom
          .one("#valid")
          .content

      )
      click(ui, "save")
      assert(
        Test::ValidationBreadth.record.saved
      )
    end

    def make_valid(ui)
      {
        len_min: "abc", len_is: "abcd", len_in: "abc", len_msg: "abc", color: "red",
        color_bare: "red", gt: "6", gte: "5", lt: "4", lte: "5", eq: "5", int: "1",
        num_msg: "1", name: "abc", adult: "yes", customized: "ok",
      }.each { |f, v| set(ui, f, v) }
    end
  end
end
