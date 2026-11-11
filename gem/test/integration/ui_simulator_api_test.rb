# frozen_string_literal: true

require_relative("support/facet_ui_harness")
require(
  "fixtures/ui_simulator_api_facets"
)

module Interfacets
  # The public Test::UiSimulator API from docs/tutorial/6-testing.md (inventory row K1):
  # visit, dom queries, trigger, timers, pubsub, url, patch, dispatch.
  class UiSimulatorApiTest < InterfacetsTest
    include(FacetUiHarness)

    A = Test::UiSimulatorApi

    def test_new__rejects_unknown_type
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: []
      )
      router = Server::BasicRouter.new(bus: server_bus, paths: {})

      error = assert_raises(ArgumentError) {
        Test::UiSimulator.new(
          bus: server_bus,
          router: router,
          type: :browser
        )
      }
      assert_equal(

        "type: :browser not allowed. Must be one of [:inline, :nodo, :mruby_wasm]",
        error.message

      )
    end

    def test_type__defaults_to_inline_unless_nodo_env_is_set
      server_bus = Server::Bus.new(
        root_url: "root_url",
        asset_paths: []
      )
      router = Server::BasicRouter.new(bus: server_bus, paths: {})

      with_env("NODO" => nil) do
        assert_equal(
          :inline,
          Test::UiSimulator
            .new(
              bus: server_bus,
              router: router
            )
            .type
        )
        assert_equal(
          :inline,

          Test::UiSimulator
            .new(
              bus: server_bus,
              router: router,
              type: nil
            )
            .type
        )
      end
      with_env("NODO" => "1") do
        assert_equal(
          :nodo,
          Test::UiSimulator
            .new(
              bus: server_bus,
              router: router
            )
            .type
        )
      end
    end

    def test_visit__renders_the_routed_facet_and_exposes_its_name
      ui = build_ui(A::HelloName)

      assert_equal(
        "Interfacets::Test::UiSimulatorApi::HelloName",
        ui.facet_name.to_s
      )
      assert_equal(

        "hello alice",

        ui
          .dom
          .one("h1")
          .content

      )
    end

    def test_visit__second_path_replaces_nothing_but_unknown_routes_raise
      ui = build_ui(A::NameHeading)
      assert_raises(StandardError) { ui.visit("/nowhere/1") }
    end

    def test_dom__queries_one_all_content_and_css
      ui = build_ui(A::UnorderedList)

      assert_equal(

        3,

        ui
          .dom
          .all("li")
          .size

      )
      assert_equal(

        %w[alpha beta alpine],

        ui
          .dom
          .all("ul li")
          .map(&:content)

      )
      assert_equal(

        "beta",

        ui
          .dom
          .one("#b")
          .content

      )
      assert_equal(

        "beta",

        ui
          .dom
          .one("li", content: "beta")
          .content

      )
      assert_equal(

        %w[alpha alpine],

        ui
          .dom
          .all("li", content: /\Aal/)
          .map(&:content)

      )
      assert_empty(
        ui.dom.all("li", content: "gamma")
      )
      assert_equal(

        "alpha",

        ui
          .dom
          .one("ul")
          .one("li", content: /alpha/)
          .content

      )
      assert_equal(

        "alphabetaalpine",

        ui
          .dom
          .one("ul")
          .content

      )
      assert_equal(

        "ul",

        ui
          .dom
          .one("ul")
          .component_name

      )
    end

    def test_one__raises_when_nothing_or_too_many_match
      ui = build_ui(A::TwoListItems)

      assert_raises(
        Test::Js::Receivers::React::Node::NoMatchesError
      ) { ui.dom.one("table") }
      error = assert_raises(
        Test::Js::Receivers::React::Node::MultipleMatchesError
      ) { ui.dom.one("li") }
      assert_equal("alpha, beta", error.message)
    end

    def test_attribute_and_props__decode_json_values
      ui = build_ui(A::WidgetWithProps)

      widget = ui.dom.one("Widget")
      assert_equal(
        "hi",
        widget.attribute("label")
      )
      assert_equal(3, widget.attribute("count"))
      assert_equal(true, widget.attribute("on"))
      assert_equal(
        { "color" => "red" },
        widget.attribute("style")
      )
      assert_nil(widget.attribute("missing"))
      assert_equal(
        "red",
        widget.props.dig("style", "color")
      )
      assert_equal(
        "hi",
        widget.props.fetch("label")
      )
    end

    def test_trigger__dispatches_the_event_and_the_view_re_renders
      ui = build_ui(A::EditAndSave)

      ui
        .dom
        .one("input")
        .trigger("onChange", "carol")
      assert_equal(

        "carol",

        ui
          .dom
          .one("span")
          .content

      )

      ui
        .dom
        .one("button")
        .trigger("onClick")
      assert(@thing.saved)
    end

    def test_node__becomes_stale_after_a_re_render
      ui = build_ui(A::CountAndIncrement)

      button = ui.dom.one("button")
      span = ui.dom.one("span")
      child_of_old_tree = ui.dom.one("button")
      button.trigger("onClick")

      stale_error = Test::Js::Receivers::React::Node::StaleNodeError
      [
        -> { button.trigger("onClick") },
        -> { span.content },
        -> { span.props },
        -> { span.component_name },
        -> { span.attribute("x") },
        -> { span.all("b") },
        -> { span.one("b") },
        -> { child_of_old_tree.content },
      ].each do |action|
        error = assert_raises(stale_error) { action.call }
        assert_includes(
          error.message,
          "This node is stale"
        )
      end

      # re-fetching works
      assert_equal(

        "1",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_stale_node__children_are_stale_too
      ui = build_ui(A::NestedCount)

      inner = (
        ui
          .dom
          .one("div")
          .one("span")
      )
      ui
        .dom
        .one("button")
        .trigger("onClick")
      assert_raises(
        Test::Js::Receivers::React::Node::StaleNodeError
      ) { inner.content }
    end

    def test_timers__register_and_fire_once_when_notified
      ui = build_ui(A::Timers)

      assert_empty(ui.timers.registrations)
      assert_nil(ui.timers.first)

      ui
        .dom
        .one("button")
        .trigger("onClick")
      assert_equal(

        1,

        ui
          .timers
          .registrations
          .size

      )
      assert_equal(

        250.0,

        ui
          .timers
          .first
          .ms

      )
      assert_same(
        ui.timers.first,
        ui.timers.last
      )
      assert_equal([250.0], ui.timers.map(&:ms))
      assert_equal(

        "count 0",

        ui
          .dom
          .one("span")
          .content

      )

      ui
        .timers
        .first
        .notify
      assert_equal(

        "count 1",

        ui
          .dom
          .one("span")
          .content

      )

      # notifying twice is a no-op
      ui
        .timers
        .first
        .notify
      assert_equal(

        "count 1",

        ui
          .dom
          .one("span")
          .content

      )

      ui
        .dom
        .one("button")
        .trigger("onClick")
      assert_equal(

        2,

        ui
          .timers
          .registrations
          .size

      )
      ui
        .timers
        .last
        .notify
      assert_equal(

        "count 2",

        ui
          .dom
          .one("span")
          .content

      )

      ui.timers.clear
      assert_empty(ui.timers.registrations)
    end

    def test_pubsub__topics_listening_and_notify
      ui = build_ui(A::PubsubTopics)

      assert_equal(
        ["room:0", "lobby"],
        ui.pubsub.topics
      )
      assert(ui.pubsub.listening?("room:0"))
      assert(ui.pubsub.listening?(:lobby))
      refute(ui.pubsub.listening?("room:1"))

      refute(
        ui.pubsub.notify("room:1", { "v" => 1 })
      )
      assert_equal(

        "alice",

        ui
          .dom
          .one("span")
          .content

      )

      assert(
        ui.pubsub.notify("room:0", { "v" => 7 })
      )
      assert_equal(

        "room:0=7",

        ui
          .dom
          .one("span")
          .content

      )

      # topics follow the view: after re-render the old topic is dropped
      ui
        .dom
        .one("button")
        .trigger("onClick")
      assert_equal(
        ["room:1", "lobby"],
        ui.pubsub.topics
      )
      refute(
        ui.pubsub.notify("room:0", { "v" => 8 })
      )
    end

    def test_pubsub__message_for_an_entity_without_on_pubsub_is_dropped
      ui = build_ui(A::PubsubWithoutCallback)

      assert(
        ui.pubsub.notify("t", { "v" => 1 })
      )
      assert_equal(

        "alice",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_url_channel__reports_the_current_url_with_query_params
      ui = build_ui(A::UrlWithQuery)

      assert_equal(
        "root_url/things/1",
        ui.url.url
      )
      ui
        .dom
        .one("button", content: "next")
        .trigger("onClick")
      assert_equal(
        "root_url/things/1?page=1&q=a+b",
        ui.url.url
      )

      assert_nil(ui.url.redirected_url)
      ui
        .dom
        .one("button", content: "leave")
        .trigger("onClick")
      assert_equal(
        { "url" => "/elsewhere", "query" => {} },
        ui.url.redirected_url
      )
    end

    def test_patch__updates_the_rendered_entity_for_the_visited_facet
      ui = build_ui(A::NameAndCount)

      ui.patch({ "name" => "patched" })
      assert_equal(

        "patched/0",

        ui
          .dom
          .one("span")
          .content

      )

      ui.patch(
        { "count" => 5 },
        facet_name: ui.facet_name,
        nesting: ["root"]
      )
      assert_equal(

        "patched/5",

        ui
          .dom
          .one("span")
          .content

      )
    end

    private

    def with_env(vars)
      old = vars.keys.to_h { [_1, ENV[_1]] }
      vars.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
      yield
    ensure
      old.each { |k, v| v.nil? ? ENV.delete(k) : ENV[k] = v }
    end
  end
end
