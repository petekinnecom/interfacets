# frozen_string_literal: true

require_relative("support/facet_ui_harness")
require_relative("support/bus_assertions")
require(
  "fixtures/template_slots_facets"
)

# Pins template / slot edge cases (inventory rows H5-H8) through a facet view.
module Interfacets
  class FacetTemplateSlotsTest < InterfacetsTest
    include(FacetUiHarness)
    include(BusAssertions)

    S = Test::TemplateSlots

    # Visits a fixture facet rendering the "Alice" Thing; assertions read the DOM.
    def visit_with(facet)
      @ui = build_ui(
        facet,
        thing: Test::Things.thing(name: "Alice")
      )
    end

    def text(sel)
      @ui
        .dom
        .one(sel)
        .content
    end

    # Routes /p to a fixture page facet whose card is a facet used as a template.
    def build_page(page)
      bus = Server::Bus.new(
        root_url: "http://test.host",
        asset_paths: [FIXTURES]
      )
      router = Server::BasicRouter.new(
        bus: bus,
        paths: { "/p" => page }
      )
      Test::UiSimulator.new(bus: bus, router: router)
    end

    def test_template__no_block_means_no_slots_and_nothing_rendered
      visit_with(S::NoBlock)
      assert_equal(
        "false",
        text("span.has-header")
      )
      assert_equal("false", text("span.has-main"))
      assert_equal(
        "false",
        text("span.has-footer")
      )
      assert_equal(

        0,

        @ui
          .dom
          .all("div.m > *")
          .size

      )
    end

    def test_template__empty_block_does_not_count_as_main
      visit_with(S::EmptyBlock)
      assert_equal("false", text("span.has-main"))
    end

    def test_slot__receives_positional_and_keyword_args
      visit_with(S::SlotArgs)
      assert_equal(
        "true",
        text("span.has-header")
      )
      assert_equal("arg1-kw", text("div.h b"))
    end

    def test_slot__rendering_a_declared_but_unfilled_slot_is_a_silent_noop
      visit_with(S::UnfilledSlot)
      assert_equal(

        0,

        @ui
          .dom
          .all("div.f > *")
          .size

      )
      assert_equal("false", text("span.has-nope"))
    end

    def test_slot__rendering_an_undeclared_slot_raises
      assert_bus_error(
        inline: [ArgumentError, "Unknown slot :sidbar (declared slots: sidebar)"]
      ) { visit_with(S::RenderUndeclaredSlot) }
    end

    def test_slot__names_may_be_rendered_as_strings
      visit_with(S::FooterOnly)
      # rendered once via :footer and once via "footer"
      assert_equal(

        %w[F],

        @ui
          .dom
          .all("div.f b")
          .map(&:content)

      )
      assert_equal(

        %w[F],

        @ui
          .dom
          .all("div.str b")
          .map(&:content)

      )
    end

    def test_main_slot__explicit_wins_and_implicit_content_is_discarded
      visit_with(S::ExplicitMainWins)
      assert_equal(

        %w[explicit],

        @ui
          .dom
          .all("div.m p")
          .map(&:content)

      )
      assert_equal("true", text("span.has-main"))
      assert_equal(

        1,

        @ui
          .dom
          .all("p")
          .size

      )
    end

    def test_main_slot__implicit_content_is_captured_not_emitted_inline
      visit_with(S::ImplicitCaptured)
      assert_equal(

        %w[before inside after],

        @ui
          .dom
          .all("p")
          .map(&:content)

      )
      assert_equal(

        %w[inside],

        @ui
          .dom
          .all("div.m p")
          .map(&:content)

      )
    end

    def test_slot__two_instances_do_not_share_slots
      visit_with(S::TwoInstances)
      assert_equal(

        %w[one-footer],

        @ui
          .dom
          .all("div.one div.f b")
          .map(&:content)

      )
      assert_equal(

        0,

        @ui
          .dom
          .all("div.two b")
          .size

      )
      assert_equal(

        "false",

        @ui
          .dom
          .one("div.two span.has-footer")
          .content

      )
      assert_equal(

        "true",

        @ui
          .dom
          .one("div.one span.has-footer")
          .content

      )
    end

    def test_template__same_template_nested_in_itself
      visit_with(S::NestedInItself)
      inner = @ui.dom.one("div.outer div.m div.inner")
      assert_equal(
        "deep",
        inner.one("div.m p").content
      )
      assert_equal(

        %w[outer-h],

        @ui
          .dom
          .one("div.outer")
          .all("div.h b")
          .map(&:content)

      )
    end

    def test_slot__sees_view_closure_values
      visit_with(S::ClosureValues)
      assert_equal("Alice", text("div.f b"))
    end

    def test_slot__calling_an_undeclared_slot_on_the_builder_raises
      assert_bus_error(
        inline: [NoMethodError, "undefined method 'sidebar' for an instance of Interfacets::Test::TemplateSlots::BoxTemplate"],
        nodo: ["NoMethodError", "undefined method 'sidebar' for Interfacets::Test::TemplateSlots::BoxTemplate"]
      ) { visit_with(S::UndeclaredSlot) }
    end

    def test_template__without_call_raises_not_implemented
      if inline?
        error = assert_raises(NotImplementedError) { visit_with(S::NoCall) }
        assert_equal(
          "NotImplementedError",
          error.message
        )
      else
        # mruby reports an exception without a message as "<location>: <class>" after the trace
        error = assert_raises(RuntimeError) { visit_with(S::NoCall) }
        assert_match(
          /client\/template\.rb:\d+:in call: NotImplementedError\z/,
          error.message.chomp
        )
      end
    end

    def test_template__missing_required_keyword_raises_argument_error
      assert_bus_error(
        inline: [ArgumentError, "missing keyword: :title"],
        nodo: ["ArgumentError", "missing keyword: title"]
      ) { visit_with(S::MissingKeyword) }
    end

    def test_template__unknown_keyword_raises_argument_error
      assert_bus_error(
        inline: [ArgumentError, "unknown keyword: :bogus"],
        nodo: ["ArgumentError", "unknown keyword: bogus"]
      ) { visit_with(S::UnknownKeyword) }
    end

    def test_slot__reserved_names_are_rejected_at_definition
      Interfacets::Client::Template::RESERVED_SLOTS.each do |name|
        err = assert_raises(ArgumentError) {
          Class.new(Interfacets::Client::Template) { slot(name) }
        }
        assert_equal(
          "Slot name :#{name} is reserved",
          err.message
        )
      end
    end


    def test_facet_template__no_block_has_no_slots
      ui = build_page(S::PageNoBlock)
      ui.visit("/p/1")
      assert_equal(

        "false",

        ui
          .dom
          .one("span.has-header")
          .content

      )
      assert_equal(

        "false",

        ui
          .dom
          .one("span.has-main")
          .content

      )
    end

    def test_facet_template__slot_receives_args_and_implicit_main
      ui = build_page(S::PageArgsAndMain)
      ui.visit("/p/1")
      assert_equal(

        "H:Hello",

        ui
          .dom
          .one("div.header b")
          .content

      )
      assert_equal(

        "body",

        ui
          .dom
          .one("div.main i")
          .content

      )
      assert_equal(

        "true",

        ui
          .dom
          .one("span.has-main")
          .content

      )
    end

    def test_facet_template__undeclared_slot_raises
      ui = build_page(S::PageUndeclaredSlot)
      if inline?
        error = assert_raises(NoMethodError) { ui.visit("/p/1") }
        assert_match(

          /\Aundefined method 'footer' for an instance of #<Class:0x\h+>\z/,
          error.message

        )
      else
        assert_bus_error(
          inline: [NoMethodError, nil],
          nodo: ["NoMethodError", "undefined method 'footer' for #<Class:0xXXXXXX>"]
        ) { ui.visit("/p/1") }
      end
    end

    def test_facet_template__reserved_slot_name_raises
      ui = build_page(S::PageReservedSlot)
      assert_bus_error(
        inline: [ArgumentError, "Slot name :call is reserved"]
      ) { ui.visit("/p/1") }
    end
  end
end
