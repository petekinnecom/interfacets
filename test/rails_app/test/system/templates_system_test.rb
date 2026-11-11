# frozen_string_literal: true

require("application_system_test_case")

class TemplatesSystemTest < ApplicationSystemTestCase
  def test_client_templates__slots_nesting_callbacks_and_mounted_facet_slots
    visit("/ui/templates/1")

    # 1. Verify LayoutTemplate wrapper and nested CardTemplate with header, implicit main, and
    # footer
    assert_selector(
      "[data-testid='layout-template']"
    )

    within(
      "[data-testid='layout-template'] [data-testid='full-card']"
    ) do
      assert_selector(
        ".card-header h1",
        text: "Header: Shared Templates Demo"
      )
      assert_selector(
        ".card-body p",
        text: "Full card main body"
      )
      assert_selector(
        "[data-testid='counter-value']",
        text: "Counter: 0"
      )
      assert_selector(
        ".card-footer [data-testid='increment-btn']",
        text: "Increment Counter"
      )

      # 2. Click interactive button inside template slot and verify state mutation & re-render
      find(
        "[data-testid='increment-btn']"
      ).click
      assert_selector(
        "[data-testid='counter-value']",
        text: "Counter: 1"
      )

      find(
        "[data-testid='increment-btn']"
      ).click
      assert_selector(
        "[data-testid='counter-value']",
        text: "Counter: 2"
      )
    end

    # 3. Verify CardTemplate with only implicit main omits header and footer wrappers
    within(
      "[data-testid='layout-template'] [data-testid='minimal-card']"
    ) do
      assert_selector(
        ".card-body p",
        text: "Minimal card body only"
      )
      assert_no_selector(".card-header")
      assert_no_selector(".card-footer")
    end

    # 4. Verify mounted child facet with slots (`render_to(:dom, slots: [:badge])`)
    within(
      "[data-testid='mounted-panel']"
    ) do
      assert_selector(
        ".panel-header .panel-label",
        text: "System Panel"
      )
      assert_selector(
        ".panel-header .panel-badge strong",
        text: "Status: Active"
      )
      assert_selector(
        ".panel-content p",
        text: "Mounted panel main slot content"
      )
    end
  end
end
