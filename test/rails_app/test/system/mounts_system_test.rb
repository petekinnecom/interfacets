# frozen_string_literal: true

require("application_system_test_case")

class MountsSystemTest < ApplicationSystemTestCase
  setup do
    Facets::Mounts::DashboardFacet.reset_state!
  end

  def test_mounts__render_reference_and_nested_with_server_attributes
    visit("/ui/mounts")

    assert_selector(
      "#header-title",
      text: "Dashboard: Operations Center"
    )
    assert_selector(
      "#header-subtitle",
      text: "Subtitle: Mount System Suite"
    )

    assert_selector(
      "#sidebar-heading",
      text: "System Overview"
    )
    assert_selector(
      "#stats-summary",
      text: "Active Projects: 7 (US-East)"
    )
  end

  def test_mounts__collection_child_client_and_nested_server_actions
    visit("/ui/mounts")

    assert_selector(
      "#task-1-label",
      text: "[TODO] Deploy Worker"
    )
    assert_selector(
      "#task-2-label",
      text: "[TODO] Verify Mounts"
    )
    assert_no_selector("#task-1-details")
    assert_no_selector("#task-2-details")

    # Trigger client-side action on task 1 only
    find("#task-1-toggle-btn").click
    assert_selector(
      "#task-1-details",
      text: "Compile MRuby WASM bundle"
    )
    assert_no_selector("#task-2-details")

    # Trigger server action on task 2 specifically
    find("#task-2-complete-btn").click

    assert_selector(
      "#task-2-label",
      text: "[DONE] Verify Mounts (Verified)"
    )
    assert_no_selector("#task-2-complete-btn")
    assert_equal(
      true,
      Facets::Mounts::DashboardFacet.state[:tasks][1].completed
    )
    assert_equal(
      false,
      Facets::Mounts::DashboardFacet.state[:tasks][0].completed
    )

    # Task 1 remains uncompleted and still has its client-side expanded state preserved
    assert_selector(
      "#task-1-label",
      text: "[TODO] Deploy Worker"
    )
    assert_selector(
      "#task-1-details",
      text: "Compile MRuby WASM bundle"
    )
  end

  def test_mounts__polymorphic_collection_counter_widget_interactions
    visit("/ui/mounts")

    # Verify heterogeneous widgets render their distinct views
    within("#widget-101.widget-text") do
      assert_selector(
        "h3.widget-kind",
        text: "Text Widget"
      )
      assert_selector(
        "#widget-101-body",
        text: "Note: All systems operational"
      )
    end

    within("#widget-102.widget-counter") do
      assert_selector(
        "h3.widget-kind",
        text: "Counter Widget"
      )
      assert_selector(
        "#widget-102-display",
        text: "Deploys Today: 3 (local bonus: 0)"
      )
    end

    # Interact with CounterWidgetFacet client action
    find("#widget-102-local-btn").click
    assert_selector(
      "#widget-102-display",
      text: "Deploys Today: 3 (local bonus: 1)"
    )

    # Interact with CounterWidgetFacet server action
    find("#widget-102-server-btn").click
    assert_selector(
      "#widget-102-display",
      text: "Deploys Today: 4 (local bonus: 1)"
    )
    assert_equal(
      4,
      Facets::Mounts::DashboardFacet.state[:widgets][1].count
    )

    # TextWidgetFacet remains intact
    assert_selector(
      "#widget-101-body",
      text: "Note: All systems operational"
    )
  end
end
