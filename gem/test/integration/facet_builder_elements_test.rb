# frozen_string_literal: true

require_relative("support/facet_ui_harness")
require_relative("support/bus_assertions")
require(
  "fixtures/builder_elements_facets"
)

module Interfacets
  # Characterization of the `render_to(:dom)` builder (inventory rows B2, B5, B6, B8, B10),
  # driven through a facet and the UiSimulator's simulated DOM.
  class FacetBuilderElementsTest < InterfacetsTest
    include(FacetUiHarness)
    include(BusAssertions)

    B = Test::BuilderElements

    def test_p__renders_a_paragraph_instead_of_kernel_puts
      ui = build_ui(B::Paragraphs)

      paragraphs = ui.dom.all("p")
      assert_equal(3, paragraphs.size)
      assert_equal(
        "a paragraph",
        paragraphs[0].content
      )
      assert_equal(
        "intro",
        paragraphs[0].attribute("id")
      )
      assert_equal(
        "block form",
        paragraphs[1].content
      )
      assert_equal("", paragraphs[2].content)
      assert_equal(
        "p",
        paragraphs[0].component_name
      )
    end

    def test_p__with_string_and_block_raises
      assert_bus_error(
        inline: [RuntimeError, "cannot pass both a block and a string"]
      ) do
        build_ui(B::ParagraphWithStringAndBlock)
      end
    end

    def test_elements__nest_with_strings_and_props
      ui = build_ui(B::NestedElements)

      div = ui.dom.one("div")
      assert_equal("one two three", div.content)
      assert_equal(
        "three",
        div.one("span").content
      )
      assert_equal(
        "box",
        div.attribute("className")
      )
      assert_equal(
        { "a" => 1, "nested" => { "b" => "two" } },
        div.attribute("data")
      )
      assert_equal(false, div.attribute("hidden"))
      assert_equal("outer", div.props.fetch("id"))
    end

    def test_builder__any_method_name_becomes_an_element_including_custom_components
      ui = build_ui(B::CustomComponents)

      assert_equal(

        "inside",

        ui
          .dom
          .one("MyWidget")
          .content

      )
      assert_equal(

        3,

        ui
          .dom
          .one("MyWidget")
          .attribute("size")

      )
      assert_equal(

        "plain",

        ui
          .dom
          .one("section")
          .content

      )
    end

    def test_lambda_props__become_event_handlers_and_receive_the_event_argument
      ui = build_ui(B::LambdaProps)

      ui
        .dom
        .one("button")
        .trigger("onClick")
      assert_equal(

        "zero-arity",

        ui
          .dom
          .one("span")
          .content

      )
      ui
        .dom
        .one("input")
        .trigger("onChange", "typed value")
      # the lambda received the event argument: it assigned it to the name
      assert_equal(

        "typed value",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_handler_prop__is_serialized_as_an_action_reference
      ui = build_ui(B::HandlerProp)

      action = (
        ui
          .dom
          .one("button")
          .attribute("onClick")
      )
      assert_equal(
        "interfacets:react-dom:action",
        action.fetch("type")
      )
      assert_kind_of(
        String,
        action.dig("payload", "id")
      )
    end

    def test_handlers__nested_in_hash_and_array_props_are_registered
      ui = build_ui(B::NestedHandlers)

      widget = ui.dom.one("Widget")
      action = widget.props.dig("callbacks", "onOpen")
      assert_equal(
        "interfacets:react-dom:action",
        action.fetch("type")
      )
      # events can be dispatched straight to the dom channel
      ui.dispatch(
        "dom",
        action.merge(
          "payload" => action.fetch("payload").merge("event" => {})
        )
      )
      assert_equal(

        "1",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_f__registers_a_named_handler_with_a_stable_id_across_renders
      ui = build_ui(B::NamedHandlers)

      ref = ->(label) {
        ui
          .dom
          .one("button", content: label)
          .attribute("onClick")
      }

      assert_equal(
        { "type" => "interfacets:react-dom:memoized-action", "payload" => { "id" => "\"inc\"" } },
        ref.("inc"),
      )
      assert_equal(
        "\"by\"",
        ref.("by").dig("payload", "id")
      )
      assert_equal(
        "7",
        ref.("fn").dig("payload", "id")
      )

      ui
        .dom
        .one("button", content: "inc")
        .trigger("onClick")
      assert_equal(

        "1",

        ui
          .dom
          .one("span")
          .content

      )
      # id unchanged after the re-render
      assert_equal(
        "\"inc\"",
        ref.("inc").dig("payload", "id")
      )

      ui
        .dom
        .one("button", content: "by")
        .trigger("onClick", 5)
      assert_equal(

        "6",

        ui
          .dom
          .one("span")
          .content

      )

      ui
        .dom
        .one("button", content: "fn")
        .trigger("onClick")
      assert_equal(

        "106",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_handlers__from_earlier_renders_stay_dispatchable_after_a_re_render
      ui = build_ui(B::HandlersAcrossRenders)

      old_action = (
        ui
          .dom
          .one("button", content: "old")
          .attribute("onClick")
      )
      ui
        .dom
        .one("button", content: "bump")
        .trigger("onClick")
      assert_empty(
        ui.dom.all("button", content: "old")
      )

      # The channel keeps every callback it has ever registered for the entity.
      ui.dispatch(

        "dom",
        old_action.merge(
          "payload" => old_action.fetch("payload").merge("event" => {})
        )

      )
      assert_equal(

        "from old handler",

        ui
          .dom
          .one("span")
          .content

      )
    end

    def test_dom_event__unknown_types_are_rejected_and_online_is_ignored
      ui = build_ui(B::SingleSpan)

      ui.dispatch(
        "dom",
        { "type" => "interfacets:react-dom:online" }
      )
      assert_equal(

        "x",

        ui
          .dom
          .one("span")
          .content

      )
      assert_bus_error(
        inline: [RuntimeError, "unknown event: {\"type\" => \"bogus\"}"],
      ) { ui.dispatch("dom", { "type" => "bogus" }) }
    end

    def test_event__for_an_unregistered_handler_raises_key_error
      ui = build_ui(B::SingleSpan)

      assert_bus_error(
        inline: [KeyError, "key not found: \"nope\""]
      ) do
        ui.dispatch(
          "dom",
          { "type" => "interfacets:react-dom:memoized-action", "payload" => { "id" => "nope" } },
        )
      end
    end

    def test_prop__references_build_a_path_marker
      ui = build_ui(B::PropReferences)

      # what the builder produced, observed from inside the view
      assert_equal(

        "true",

        ui
          .dom
          .one("#dotted")
          .content

      )
      assert_equal(

        '["title"]',

        ui
          .dom
          .one("#symbol-path")
          .content

      )
      assert_equal(

        '["a", "b", 0]',

        ui
          .dom
          .one("#array-path")
          .content

      )

      marker = (
        ui
          .dom
          .one("Widget")
          .props
          .fetch("value")
      )
      assert_equal(
        "interfacets:react-dom:prop",
        marker.fetch("type")
      )
      assert_equal(
        ["form", "name"],
        marker.dig("payload", "path")
      )
    end

    def test_array_props__reach_the_simulated_dom
      layout = build_ui(B::ArrayProps).dom.one("Layout")

      assert_equal(
        ["a", "b"],
        layout.props.fetch("tags")
      )
      assert_equal(
        [[1, 2], [3]],
        layout.props.fetch("matrix")
      )
      assert_equal(
        { "list" => [1, "x"] },
        layout.props.fetch("nested")
      )
    end

    def test_capture__elements_are_passed_as_props_and_returned_as_nodes
      ui = build_ui(B::Captured)

      layout = ui.dom.one("Layout")
      # the simulator cannot know where a component renders captured content, so it is
      # neither inline nor a child of the component: only available via the prop
      assert_equal(

        0,

        ui
          .dom
          .all("h1")
          .size

      )
      assert_equal(0, layout.all("h1, p").size)
      header = layout.attribute("header")
      assert_equal(
        ["The header"],
        header.map(&:content)
      )
      assert_equal(
        "h1",
        header.first.component_name
      )
      assert_equal(
        ["The body"],
        layout.props["body"].map(&:content)
      )
      assert_equal(

        "after",

        ui
          .dom
          .one("footer")
          .content

      )
    end

    def test_capture__without_a_block_raises
      assert_bus_error(
        inline: [ArgumentError, "ArgumentError"]
      ) do
        build_ui(B::CaptureWithoutBlock)
      end
    end
  end
end
