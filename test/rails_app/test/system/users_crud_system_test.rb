# frozen_string_literal: true

require("application_system_test_case")

class UsersCrudSystemTest < ApplicationSystemTestCase
  def test_user_form__hydration_and_controlled_inputs
    user = User.create!(
      name: "Alice Smith",
      bio: "Initial biography"
    )

    visit("/ui/users/#{user.id}")

    assert_selector(
      "p",
      text: "User ID: #{user.id}"
    )
    assert_field(
      "user-name",
      with: "Alice Smith"
    )
    assert_field(
      "user-bio",
      with: "Initial biography"
    )
    assert_selector(
      "#name-preview",
      text: "Preview: Alice Smith"
    )
    assert_no_selector("#dirty-indicator")
  end

  def test_user_form__client_reactivity_and_dirty_tracking
    user = User.create!(
      name: "Bob Jones",
      bio: "Original bio"
    )

    visit("/ui/users/#{user.id}")

    assert_field("user-name", with: "Bob Jones")
    assert_selector(
      "#name-preview",
      text: "Preview: Bob Jones"
    )
    assert_no_selector("#dirty-indicator")

    set_input_value("#user-name", "Robert Jones")

    assert_selector(
      "#name-preview",
      text: "Preview: Robert Jones"
    )
    assert_selector(
      "#dirty-indicator",
      text: "Unsaved changes"
    )
    assert_equal("Bob Jones", user.reload.name)

    click_button("Revert")

    assert_field("user-name", with: "Bob Jones")
    assert_selector(
      "#name-preview",
      text: "Preview: Bob Jones"
    )
    assert_no_selector("#dirty-indicator")
  end

  def test_user_form__server_action_round_trip
    user = User.create!(
      name: "Charlie",
      bio: "Old bio"
    )

    visit("/ui/users/#{user.id}")

    assert_field("user-name", with: "Charlie")
    assert_field("user-bio", with: "Old bio")

    set_input_value(
      "#user-name",
      "Charlie Updated"
    )
    set_input_value(
      "#user-bio",
      "Updated bio via textarea transform"
    )

    assert_selector(
      "#dirty-indicator",
      text: "Unsaved changes"
    )

    click_button("Save")

    assert_no_selector("#dirty-indicator")
    assert_field(
      "user-name",
      with: "Charlie Updated"
    )
    assert_field(
      "user-bio",
      with: "Updated bio via textarea transform"
    )

    user.reload
    assert_equal("Charlie Updated", user.name)
    assert_equal(
      "Updated bio via textarea transform",
      user.bio
    )
  end

  def test_user_form__creates_new_record
    initial_count = User.count

    visit("/ui/users/new")

    assert_selector("p", text: "User ID: nil")

    set_input_value("#user-name", "Brand New User")
    set_input_value(
      "#user-bio",
      "Created from /ui/users/new"
    )

    assert_selector(
      "#dirty-indicator",
      text: "Unsaved changes"
    )

    click_button("Save")

    assert_no_selector("#dirty-indicator")
    assert_equal(initial_count + 1, User.count)

    new_user = User.order(:id).last
    assert_equal(
      "Brand New User",
      new_user.name
    )
    assert_equal(
      "Created from /ui/users/new",
      new_user.bio
    )
    assert_selector(
      "p",
      text: "User ID: #{new_user.id}"
    )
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
