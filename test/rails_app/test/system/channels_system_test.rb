# frozen_string_literal: true

require("application_system_test_case")

class ChannelsSystemTest < ApplicationSystemTestCase
  setup do
    Facets::Channels::LiveFacet.reset_db!
  end

  def test_timer_channel__callback_updates_status_after_delay
    visit("/ui/channels/1")

    assert_selector("#timer-status", text: "Idle")

    click_button("Start Timer")

    assert_selector(
      "#timer-status",
      text: "Timer Fired!"
    )
  end

  def test_pubsub__dynamic_topic_subscriptions_and_nested_bubbling
    visit("/ui/channels/1")

    assert_selector(
      "#page-title",
      text: "Backups Page"
    )
    assert_selector(
      "#page-id",
      text: "debug/backups"
    )
    assert_selector("#child-run", text: "Run: 42")

    topics = page.evaluate_script(
      "window.__interfacetsTestPubsub.topics()"
    )
    assert_equal(
      [
        "hub:page:debug/backups",
        "global:announcements",
        "extra:debug/backups",
        "backup_run:42",
      ].sort,
      topics.sort,
    )

    # Switch child run topic -> unsubscribes old run topic and subscribes new run topic
    click_button("Switch Run")
    assert_selector("#child-run", text: "Run: 99")

    topics = page.evaluate_script(
      "window.__interfacetsTestPubsub.topics()"
    )
    assert_includes(topics, "backup_run:99")
    refute_includes(topics, "backup_run:42")

    # Clear child run -> unsubscribes child run topic completely
    click_button("Clear Run")
    assert_selector(
      "#child-run",
      text: "Run: none"
    )

    topics = page.evaluate_script(
      "window.__interfacetsTestPubsub.topics()"
    )
    refute_includes(topics, "backup_run:99")
    assert_equal(
      [
        "hub:page:debug/backups",
        "global:announcements",
        "extra:debug/backups",
      ].sort,
      topics.sort,
    )

    # Switch parent page_id -> updates parent topics dynamically
    click_button("Switch Page Topic")
    assert_selector(
      "#page-id",
      text: "debug/restores"
    )

    topics = page.evaluate_script(
      "window.__interfacetsTestPubsub.topics()"
    )
    assert_equal(
      [
        "hub:page:debug/restores",
        "global:announcements",
        "extra:debug/restores",
      ].sort,
      topics.sort,
    )
  end

  def test_pubsub__direct_patch_respects_protect_during_patch
    visit("/ui/channels/1")

    assert_selector(
      "#page-title",
      text: "Backups Page"
    )
    assert_selector("#page-status", text: "idle")

    # 1. When title is clean on the client, direct patch updates both status and title
    notified = page.evaluate_script(<<~JS)
      window.__interfacetsTestPubsub.notify("hub:page:debug/backups", {
        attributes: { status: "running", title: "Server Updated Title" }
      })
    JS
    assert_equal(true, notified)

    assert_selector(
      "#page-status",
      text: "running"
    )
    assert_selector(
      "#page-title",
      text: "Server Updated Title"
    )

    # 2. When user edits title locally (making it dirty) and adds an unpersisted draft item,
    # a direct patch updates clean fields (status & persisted items) while preserving dirty title
    # and draft item
    click_button("Edit Title Locally")
    click_button("Add Draft Item")

    assert_selector(
      "#page-title",
      text: "Local Dirty Title"
    )
    assert_selector(
      ".channel-item",
      text: "Draft Item:draft"
    )

    page.evaluate_script(<<~JS)
      window.__interfacetsTestPubsub.notify("hub:page:debug/backups", {
        attributes: {
          status: "completed",
          title: "Another Server Title",
          items: [
            { id: "10", title: "Daily Backup", status: "completed" },
            { id: "11", title: "Weekly Backup", status: "queued" }
          ]
        }
      })
    JS

    assert_selector(
      "#page-status",
      text: "completed"
    )
    assert_selector(
      ".channel-item",
      text: "Daily Backup:completed"
    )
    assert_selector(
      ".channel-item",
      text: "Weekly Backup:queued"
    )
    assert_selector(
      ".channel-item",
      text: "Draft Item:draft"
    )
    assert_selector(
      "#page-title",
      text: "Local Dirty Title"
    )

    # 3. Also test direct dispatchPatch via window.__interfacetsTestPubsub.dispatchPatch
    page.evaluate_script(<<~JS)
      window.__interfacetsTestPubsub.dispatchPatch({
        payload: {
          facet: "Facets::Channels::LiveFacet",
          action: "patch",
          nesting: ["root"],
          payload: {
            attributes: {
              status: "archived",
              title: "Ignored By Protect"
            }
          }
        }
      })
    JS

    assert_selector(
      "#page-status",
      text: "archived"
    )
    assert_selector(
      "#page-title",
      text: "Local Dirty Title"
    )
  end

  def test_pubsub__signal_refresh_preserves_dirty_fields_and_drafts
    visit("/ui/channels/1")

    assert_selector(
      "#page-title",
      text: "Backups Page"
    )
    assert_selector("#page-status", text: "idle")
    assert_selector(
      ".channel-item",
      text: "Daily Backup:running"
    )

    # Make local dirty edit to protected title and add unpersisted draft item
    click_button("Edit Title Locally")
    click_button("Add Draft Item")

    assert_selector(
      "#page-title",
      text: "Local Dirty Title"
    )
    assert_selector(
      ".channel-item",
      text: "Draft Item:draft"
    )

    # Mutate server state in the background
    record = Facets::Channels::LiveFacet.db["1"]
    record[:title] = "Server Overwritten Title"
    record[:status] = "completed"
    record[:items].first[:status] = "completed"
    record[:items] << { id: "11", title: "Weekly Backup", status: "queued" }

    # Notify an unsubscribed topic -> returns false
    unsubscribed_result = page.evaluate_script(<<~JS)
      window.__interfacetsTestPubsub.notify("hub:page:other", { action: "refresh" })
    JS
    assert_equal(false, unsubscribed_result)

    # Notify subscribed topic -> triggers server refresh and merges as patch
    subscribed_result = page.evaluate_script(<<~JS)
      window.__interfacetsTestPubsub.notify("hub:page:debug/backups", { action: "refresh" })
    JS
    assert_equal(true, subscribed_result)

    # Clean server fields and collection updates applied
    assert_selector(
      "#page-status",
      text: "completed"
    )
    assert_selector(
      ".channel-item",
      text: "Daily Backup:completed"
    )
    assert_selector(
      ".channel-item",
      text: "Weekly Backup:queued"
    )

    # Unpersisted draft item and dirty protected title preserved!
    assert_selector(
      ".channel-item",
      text: "Draft Item:draft"
    )
    assert_selector(
      "#page-title",
      text: "Local Dirty Title"
    )
  end
end
