# frozen_string_literal: true

require("application_system_test_case")

class ValidationsSystemTest < ApplicationSystemTestCase
  setup do
    Facets::Validations::FormFacet.reset_db!
  end

  def test_client_validation__pristine_vs_touched_visibility
    # Record 1 starts with an initially blank username ("")
    visit("/ui/validations/1")

    assert_selector(
      "h1",
      text: "User Validation Form"
    )
    # Automatic validation populates errors on the entity even when pristine
    assert_selector(
      "#username-has-errors",
      text: "has-errors"
    )
    # However, the error message is NOT visible until touched, edited, or submitted
    assert_no_selector("#username-error")

    # Touch/blur the username field without typing
    find("#username-input").click
    find("h1").click # click outside to blur

    assert_selector(
      "#username-error",
      text: "can't be blank"
    )

    # Revert resets touched state so error is hidden again on the pristine invalid field
    click_button("Revert")
    assert_no_selector("#username-error")

    # Clicking submit check (submitted!) makes all validation errors visible immediately
    click_button("Submit Check")
    assert_selector(
      "#username-error",
      text: "can't be blank"
    )
  end

  def test_client_validation__gate_prevents_persistence_and_revert_resets
    # Record 2 starts valid: username "Alice", email "valid@example.com", age "25"
    visit("/ui/validations/2")

    assert_selector(
      "h1",
      text: "User Validation Form"
    )
    assert_no_selector("#username-error")
    assert_no_selector("#email-error")
    assert_no_selector("#age-error")

    # Enter invalid values on client:
    # 1) username too short (< 3 chars)
    set_input_value("#username-input", "Al")
    assert_selector(
      "#username-error",
      text: "is too short (minimum is 3)"
    )

    # 2) invalid email format (missing @)
    set_input_value(
      "#email-input",
      "invalid-email"
    )
    assert_selector(
      "#email-error",
      text: "is invalid"
    )

    # 3) age < 18
    set_input_value("#age-input", "16")
    assert_selector(
      "#age-error",
      text: "must be greater than or equal to 18"
    )

    # Clicking Save with invalid client state does not persist to server
    click_button("Save")
    assert_no_selector("#save-status")
    record = Facets::Validations::FormFacet.db.fetch("2")
    assert_equal("Alice", record.username)
    assert_equal(
      "valid@example.com",
      record.email
    )
    assert_equal("25", record.age)
    refute(record.saved)

    # Revert single attribute (:username) resets only username and hides its error
    click_button("Revert Username")
    assert_no_selector("#username-error")
    assert_field(
      "username-input",
      with: "Alice"
    )
    assert_selector(
      "#email-error",
      text: "is invalid"
    )
    assert_selector(
      "#age-error",
      text: "must be greater than or equal to 18"
    )

    # Revert all resets all inputs and hides all errors
    click_button("Revert")
    assert_no_selector("#username-error")
    assert_no_selector("#email-error")
    assert_no_selector("#age-error")
    assert_field(
      "username-input",
      with: "Alice"
    )
    assert_field(
      "email-input",
      with: "valid@example.com"
    )
    assert_field("age-input", with: "25")
  end

  def test_server_validation__error_merging_and_recovery_on_edit
    # Record 3 has valid client attributes ("Bob", "taken@example.com", "30")
    visit("/ui/validations/3")

    assert_selector(
      "h1",
      text: "User Validation Form"
    )
    assert_no_selector("#email-error")
    assert_no_selector("#save-status")

    # Client validations pass, so Save sends request to server, which adds origin: :server error
    click_button("Save")

    # Server error is immediately visible in the browser DOM
    assert_selector(
      "#email-error",
      text: "has already been taken"
    )
    assert_no_selector("#save-status")
    refute(
      Facets::Validations::FormFacet
        .db
        .fetch("3")
        .saved
    )

    # Typing a new email immediately clears the server error
    set_input_value(
      "#email-input",
      "unique@example.com"
    )
    assert_no_selector("#email-error")

    # Subsequent Save succeeds and renders "Saved!" indicator
    click_button("Save")
    assert_selector("#save-status", text: "Saved!")

    record = Facets::Validations::FormFacet.db.fetch("3")
    assert(record.saved)
    assert_equal(
      "unique@example.com",
      record.email
    )
  end

  def test_server_validation__merge_record_errors_integration
    visit("/ui/validations/2")

    assert_selector(
      "h1",
      text: "User Validation Form"
    )
    set_input_value(
      "#email-input",
      "model_taken@example.com"
    )
    click_button("Save")

    assert_selector(
      "#email-error",
      text: "has already been taken in model"
    )
    assert_no_selector("#save-status")

    set_input_value(
      "#email-input",
      "fresh@example.com"
    )
    assert_no_selector("#email-error")

    click_button("Save")
    assert_selector("#save-status", text: "Saved!")
  end

  private

  def set_input_value(selector, value)
    page.execute_script(<<~JS, find(selector), value)
      const el = arguments[0];
      const val = arguments[1];
      const proto = el.tagName === 'TEXTAREA' ? window.HTMLTextAreaElement.prototype : window.HTMLInputElement.prototype;
      const nativeValueSetter = Object.getOwnPropertyDescriptor(proto, 'value').set;
      nativeValueSetter.call(el, val);
      el.dispatchEvent(new Event('input', { bubbles: true }));
      el.dispatchEvent(new Event('change', { bubbles: true }));
    JS
  end
end
