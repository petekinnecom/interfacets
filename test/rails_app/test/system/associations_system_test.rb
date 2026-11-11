# frozen_string_literal: true

require("application_system_test_case")

class AssociationsSystemTest < ApplicationSystemTestCase
  def test_has_one_reference__address_lifecycle
    user = User.create!(name: "Clark Kent")

    visit("/ui/users/#{user.id}")

    assert_selector("button", text: "Add Address")
    assert_no_selector("#address-city")

    click_button("Add Address")

    assert_selector("#address-city")
    set_input_value("#address-city", "Metropolis")
    assert_field(
      "address-city",
      with: "Metropolis"
    )

    click_button("Save")

    # Wait for save to complete and verify in DB
    wait_until(5) do
      user
        .reload
        .address
        &.city == "Metropolis"
    end
    assert_equal(
      "Metropolis",
      user
        .reload
        .address
        .city
    )

    click_button("Delete Address")
    assert_no_selector("#address-city")
    assert_selector("button", text: "Add Address")

    click_button("Save")

    wait_until(5) do
      user
        .reload
        .address
        .nil?
    end
    assert_nil(user.reload.address)
  end

  def test_has_many_collection__phone_numbers_lifecycle
    user = User.create!(name: "Bruce Wayne")
    user.phone_numbers.create!(value: "555-0001")

    visit("/ui/users/#{user.id}")

    assert_selector(
      "label",
      text: "Phone number: 1"
    )
    assert_no_selector(
      "label",
      text: "Phone number: 2"
    )

    click_button("Add Phone Number")
    assert_selector(
      "label",
      text: "Phone number: 2"
    )

    click_button("Add Phone Number")
    assert_selector(
      "label",
      text: "Phone number: 3"
    )

    within(
      find(
        "label",
        text: "Phone number: 1"
      ).find(:xpath, "..")
    ) do
      set_input_value(
        find("input"),
        "555-0001-updated"
      )
      assert_selector(
        "input[value='555-0001-updated']"
      )
    end

    within(
      find(
        "label",
        text: "Phone number: 2"
      ).find(:xpath, "..")
    ) do
      set_input_value(find("input"), "555-0002")
      assert_selector("input[value='555-0002']")
    end

    within(
      find(
        "label",
        text: "Phone number: 3"
      ).find(:xpath, "..")
    ) do
      set_input_value(find("input"), "555-0003")
      assert_selector("input[value='555-0003']")
    end

    click_button("Save")

    wait_until(5) do
      user
        .reload
        .phone_numbers
        .pluck(:value)
        .sort == ["555-0001-updated", "555-0002", "555-0003"]
    end
    assert_equal(
      ["555-0001-updated", "555-0002", "555-0003"],
      user
        .reload
        .phone_numbers
        .pluck(:value)
        .sort,
    )

    within(
      find(
        "label",
        text: "Phone number: 2"
      ).find(:xpath, "..")
    ) do
      click_button("Remove Phone Number")
    end

    assert_no_selector(
      "label",
      text: "Phone number: 3"
    )
    assert_selector(
      "label",
      text: "Phone number: 1"
    )
    assert_selector(
      "label",
      text: "Phone number: 2"
    )

    click_button("Save")

    wait_until(5) do
      user
        .reload
        .phone_numbers
        .pluck(:value)
        .size == 2
    end
    assert_equal(
      ["555-0001-updated", "555-0003"],
      user
        .reload
        .phone_numbers
        .pluck(:value)
        .sort,
    )
  end

  private

  def set_input_value(element_or_selector, value)
    el = element_or_selector.is_a?(String) ? find(element_or_selector) : element_or_selector
    page.execute_script(<<~JS, el, value)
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
