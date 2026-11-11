# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_builder_elements_test: one per scenario, each rendering through the dom
    # builder. Anything a test needs to observe is rendered into the DOM (the view may run in
    # mruby).
    module BuilderElements
      module Paragraphs
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.p("a paragraph", id: "intro")
            c.p do
              c.str("block form")
            end
            c.p
          end
        end
      end

      module ParagraphWithStringAndBlock
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.p("string") { c.str("and block") }
          end
        end
      end

      module NestedElements
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.div(
              id: "outer",
              className: "box",
              data: { a: 1, nested: { b: "two" } },

              hidden: false
            ) do
              c.string("one ")
              c.str("two ")
              c.span("three")
            end
          end
        end
      end

      module CustomComponents
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.MyWidget(size: 3) { c.str("inside") }
            c.section("plain")
          end
        end
      end

      module LambdaProps
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.name)
            c.button(
              "zero",
              onClick: -> { thing.name = "zero-arity" }
            )
            c.input(
              onChange: ->(value) { thing.name = value }
            )
          end
        end
      end

      module HandlerProp
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.button("go", onClick: -> {})
          end
        end
      end

      module NestedHandlers
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.count.to_s)
            c.Widget(
              callbacks: { onOpen: -> { thing.count += 1 } },
            )
          end
        end
      end

      module NamedHandlers
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.count.to_s)
            c.button(
              "inc",
              onClick: c.f("inc") { thing.count += 1 }
            )
            c.button(
              "by",
              onClick: c.f(
                :by,
                ->(n) { thing.count += n }
              )
            )
            c.button(
              "fn",
              onClick: c.function(7) { thing.count += 100 }
            )
          end
        end
      end

      module HandlersAcrossRenders
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.name)
            c.button(
              "old",
              onClick: c.f("only-first") {
                thing.name = "from old handler"
              }
            ) if thing.count.zero?
            c.button(
              "bump",
              onClick: -> { thing.count += 1 }
            )
          end
        end
      end

      module SingleSpan
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) { |c| c.span("x") }
        end
      end

      module PropReferences
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            dotted = c.prop("form.name")
            symbol = c.prop(:title)
            array = c.prop(["a", "b", 0])
            c.span(

              (dotted == { type: "interfacets:react-dom:prop",
payload: { path: ["form", "name"] } }).to_s,
              id: "dotted"
            )
            c.span(
              symbol.dig(:payload, :path).inspect,
              id: "symbol-path"
            )
            c.span(
              array.dig(:payload, :path).inspect,
              id: "array-path"
            )
            c.Widget(value: dotted)
          end
        end
      end

      module ArrayProps
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.Layout(
              tags: ["a", "b"],
              matrix: [[1, 2], [3]],
              nested: { list: [1, "x"] }
            )
          end
        end
      end

      module Captured
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.Layout(
              header: c.capture { c.h1("The header") },
              body: c.capture { c.p("The body") },
            )
            c.footer("after")
          end
        end
      end

      module CaptureWithoutBlock
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) { |c| c.Layout(header: c.capture) }
        end
      end
    end
  end
end
