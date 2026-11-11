# frozen_string_literal: true

require("application_system_test_case")

# What a facet raising inside the mruby client looks like to the outside world.
class WasmErrorsSystemTest < ApplicationSystemTestCase
  setup do
    expect_js_console_errors!
    visit("/ui/wasm_lab/errors")
    assert_selector("#count", text: "count: 0")
    drain_js_console_errors
  end

  # The console gets one entry per line: class, message, then backtrace lines,
  # and the lines can trickle in. Wait for the expected fragment, the last
  # backtrace line and a quiet period so nothing leaks into the next test.
  def wait_for_console_errors(expected_fragment, settle: 0.5)
    messages = []
    last_change = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    wait_until do
      fresh = drain_js_console_errors
      now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
      messages.concat(fresh)
      last_change = now unless fresh.empty?
      messages.any? { _1.include?(expected_fragment) } &&
        messages.any? { _1.include?("errors_facet.rb:") } &&
        now - last_change >= settle
    end
    messages
  end

  teardown do
    drain_js_console_errors
  end

  def test_runtime_error__logged_with_class_message_and_backtrace
    click_button("Boom")
    messages = wait_for_console_errors("kaboom from facet")

    assert(
      messages.any? { _1.end_with?(" RuntimeError") },
      messages.join("\n")
    )
    assert(
      messages.any? { _1.include?("kaboom from facet") }
    )
    assert(
      messages.any? {
        _1.include?("wasm_lab/errors_facet.rb:")
      },
      "backtrace should point at facet source"
    )
  end

  def test_custom_exception__keeps_class_name
    click_button("Boom Custom")
    messages = wait_for_console_errors("custom argument problem")
    assert(
      messages.any? { _1.end_with?(" ArgumentError") },
      messages.join("\n")
    )
  end

  def test_no_method_error__names_missing_method
    click_button("Boom NoMethod")
    messages = wait_for_console_errors(
      "undefined method 'does_not_exist'"
    )
    assert(
      messages.any? { _1.end_with?(" NoMethodError") },
      messages.join("\n")
    )
  end

  def test_failed_event__does_not_render_and_later_events_work
    click_button("Increment")
    assert_selector("#count", text: "count: 1")

    click_button("Boom")
    wait_for_console_errors("kaboom from facet")
    assert_selector("#count", text: "count: 1")

    click_button("Increment")
    assert_selector("#count", text: "count: 2")
  end
end
