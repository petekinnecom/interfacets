# frozen_string_literal: true

require("test_helper")

class ApplicationSystemTestCase < ActionDispatch::SystemTestCase
  driven_by(
    :selenium,
    using: :headless_chrome,
    screen_size: [1400, 1400]
  ) do |options|
    options.add_argument("--no-sandbox")
    options.add_argument("--disable-dev-shm-usage")
    options.add_option(
      "goog:loggingPrefs",
      { browser: "ALL" }
    )
  end

  # Discard console output left over from earlier tests.
  setup do
    drain_js_console_errors
  end

  def before_teardown
    assert_no_js_console_errors! unless @js_console_errors_expected
  ensure
    super
  end

  # Polls the block until it is truthy (Capybara retries it), failing once the timeout passes.
  def wait_until(timeout = Capybara.default_max_wait_time)
    page.document.synchronize(
      timeout,
      errors: [Capybara::ExpectationNotMet]
    ) do
      raise(
        Capybara::ExpectationNotMet.new(
          "condition not met within #{timeout}s"
        )
      ) unless yield
    end
  end

  # Opt-out for tests that deliberately make the mruby client raise. Browser
  # console errors are then not asserted away; read them with
  # `drain_js_console_errors` instead.
  def expect_js_console_errors!
    @js_console_errors_expected = true
  end

  # Returns (and clears) the SEVERE/ERROR console messages seen since the last call.
  def drain_js_console_errors
    logs = (
      page
        .driver
        .browser
        .logs
        .get(:browser)
    )
    (
      logs
        .select {
          %w[SEVERE ERROR].include?(

            _1
              .level
              .to_s
              .upcase

          )
        }
        .reject { _1.message.include?("favicon.ico") }
        .map(&:message)
    )
  end

  private

  def assert_no_js_console_errors!
    errors = drain_js_console_errors
    return if errors.empty?

    flunk(
      "JavaScript console error(s) detected:\n\n#{errors.uniq.join("\n\n")}"
    )
  end
end
