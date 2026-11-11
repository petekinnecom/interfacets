# frozen_string_literal: true

require("application_system_test_case")

class NavigationSystemTest < ApplicationSystemTestCase
  def test_spa_link__navigates_without_full_page_reload
    visit("/ui/nav/items")

    assert_selector(
      "[data-testid='items-index'] h1",
      text: "Items Index"
    )
    assert_current_path("/ui/nav/items")

    # Set a marker on window to verify SPA navigation without a full page reload
    page.execute_script("window.__spaMarker = true")
    assert_equal(
      true,
      page.evaluate_script("window.__spaMarker")
    )

    # Click the <a href="/ui/nav/item/42"> link
    find("[data-testid='link-item-42']").click

    # Verify ItemShowFacet renders Item 42 and URL updates
    assert_selector(
      "[data-testid='item-show'] [data-testid='item-heading']",
      text: "Item 42"
    )
    assert_selector(
      "[data-testid='item-details']",
      text: "Details for Item 42"
    )
    assert_current_path("/ui/nav/item/42")

    # Verify window.__spaMarker is still true (proving no full page reload occurred)
    assert_equal(
      true,
      page.evaluate_script("window.__spaMarker")
    )
  end

  def test_programmatic_navigation__channel_url_query_params_and_path
    visit("/ui/nav/items")

    assert_selector(
      "[data-testid='items-index'] h1",
      text: "Items Index"
    )
    assert_selector(
      "[data-testid='current-filter']",
      text: "Filter: all"
    )
    assert_selector(
      "[data-testid='current-tab']",
      text: "Tab: default"
    )

    page.execute_script("window.__spaMarker = true")

    # 1. Test url.path with query params via render_to(:url)
    find(
      "[data-testid='btn-tab-archived']"
    ).click
    assert_selector(
      "[data-testid='current-tab']",
      text: "Tab: archived"
    )
    assert_current_path("/ui/nav/items?tab=archived")
    assert_equal(
      true,
      page.evaluate_script("window.__spaMarker")
    )

    # 2. Test channel(:url).navigate with query parameters (fetches from server with query:)
    find(
      "[data-testid='btn-filter-active']"
    ).click
    assert_selector(
      "[data-testid='current-filter']",
      text: "Filter: active"
    )
    assert_current_path("/ui/nav/items?filter=active")
    assert_equal(
      true,
      page.evaluate_script("window.__spaMarker")
    )

    # 3. Test channel(:url).navigate("/nav/item/99")
    find(
      "[data-testid='btn-navigate-item-99']"
    ).click
    assert_selector(
      "[data-testid='item-show'] [data-testid='item-heading']",
      text: "Item 99"
    )
    assert_selector(
      "[data-testid='item-details']",
      text: "Details for Item 99"
    )
    assert_current_path("/ui/nav/item/99")
    assert_equal(
      true,
      page.evaluate_script("window.__spaMarker")
    )

    # Navigate back to items index via programmatic button
    find(
      "[data-testid='btn-back-items']"
    ).click
    assert_selector(
      "[data-testid='items-index'] h1",
      text: "Items Index"
    )
    assert_current_path("/ui/nav/items")

    # 4. Test channel(:url).render("/nav/item/77")
    find(
      "[data-testid='btn-render-item-77']"
    ).click
    assert_selector(
      "[data-testid='item-show'] [data-testid='item-heading']",
      text: "Item 77"
    )
    assert_current_path("/ui/nav/item/77")
    assert_equal(
      true,
      page.evaluate_script("window.__spaMarker")
    )
  end

  def test_browser_history__popstate_restores_facets_in_place
    visit("/ui/nav/items")

    assert_selector(
      "[data-testid='items-index'] h1",
      text: "Items Index"
    )
    assert_current_path("/ui/nav/items")

    page.execute_script("window.__spaMarker = true")

    # Navigate from /ui/nav/items -> /ui/nav/item/42
    find("[data-testid='link-item-42']").click
    assert_selector(
      "[data-testid='item-show'] [data-testid='item-heading']",
      text: "Item 42"
    )
    assert_current_path("/ui/nav/item/42")

    # Go back in browser history -> should trigger popstate and render ItemsIndexFacet
    page.go_back
    assert_selector(
      "[data-testid='items-index'] h1",
      text: "Items Index"
    )
    assert_current_path("/ui/nav/items")
    assert_equal(
      true,
      page.evaluate_script("window.__spaMarker")
    )

    # Go forward in browser history -> should trigger popstate and render ItemShowFacet ("Item 42")
    page.go_forward
    assert_selector(
      "[data-testid='item-show'] [data-testid='item-heading']",
      text: "Item 42"
    )
    assert_current_path("/ui/nav/item/42")
    assert_equal(
      true,
      page.evaluate_script("window.__spaMarker")
    )
  end
end
