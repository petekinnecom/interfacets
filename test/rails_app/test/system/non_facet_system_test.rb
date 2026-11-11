# frozen_string_literal: true

require("application_system_test_case")

class NonFacetSystemTest < ApplicationSystemTestCase
  def test_application_js__no_type_error_without_worker_element
    visit("/test/without_worker")
    assert_selector("h1", text: "Without Worker")
  end

  def test_application_js__no_type_error_with_default_layout
    visit("/test/plain")
    assert_selector("h1", text: "Plain Page")
  end
end
