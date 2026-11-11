# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for ui_simulator_api_test: one per scenario.
    module UiSimulatorApi
      module HelloName
        include(Interfacets::Test::ThingFacet)
        view { |thing| render_to(:dom) { |c| c.h1("hello #{thing.name}") } }
      end

      module NameHeading
        include(Interfacets::Test::ThingFacet)
        view { |thing| render_to(:dom) { |c| c.h1(thing.name) } }
      end

      module UnorderedList
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.ul(className: "list") do
              c.li("alpha", id: "a")
              c.li("beta", id: "b")
              c.li("alpine", id: "c")
            end
          end
        end
      end

      module TwoListItems
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.li("alpha")
            c.li("beta")
          end
        end
      end

      module WidgetWithProps
        include(Interfacets::Test::ThingFacet)
        view do |_thing|
          render_to(:dom) do |c|
            c.Widget(
              label: "hi",
              count: 3,
              on: true,
              off: false,
              nothing: nil,

              style: { color: "red" }
            )
          end
        end
      end

      module EditAndSave
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.name)
            c.input(
              onChange: ->(v) { thing.name = v }
            )
            c.button(
              "save",
              onClick: -> { thing.save }
            )
          end
        end
      end

      module CountAndIncrement
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.count.to_s)
            c.button(
              "inc",
              onClick: -> { thing.count += 1 }
            )
          end
        end
      end

      module NestedCount
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.div do
              c.span(thing.count.to_s)
            end
            c.button(
              "inc",
              onClick: -> { thing.count += 1 }
            )
          end
        end
      end

      module Timers
        include(Interfacets::Test::ThingFacet)
        client_entity do
          def start_timers
            channel(:timer).callback(in_ms: 250.0) { self.count = (count || 0) + 1 }
          end
        end
        view do |thing|
          render_to(:dom) do |c|
            c.span("count #{thing.count}")
            c.button(
              "arm",
              onClick: -> { thing.start_timers }
            )
          end
        end
      end

      module PubsubTopics
        include(Interfacets::Test::ThingFacet)
        client_entity do
          def on_pubsub(topic:, data:)
            self.name = "#{topic}=#{data.fetch("v", "-")}"
          end
        end
        view do |thing|
          render_to(:dom) do |c|
            c.span(thing.name)
            c.button(
              "next",
              onClick: -> { thing.count += 1 }
            )
          end
          render_to(:pubsub) do |c|
            # blank names are skipped, duplicates collapse, arrays flatten, symbols are stringified
            c.listen(
              "room:#{thing.count}",
              "",
              nil,
              "room:#{thing.count}",
              [:lobby, " "]
            )
          end
        end
      end

      module PubsubWithoutCallback
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) { |c| c.span(thing.name) }
          render_to(:pubsub) { |c| c.listen("t") }
        end
      end

      module UrlWithQuery
        include(Interfacets::Test::ThingFacet)
        view do |thing|
          render_to(:dom) do |c|
            c.button(
              "next",
              onClick: -> { thing.count += 1 }
            )
            c.button(
              "leave",
              onClick: -> { channel(:url).redirect("/elsewhere") }
            )
          end
          render_to(:url) do |c|
            thing.count.zero? ? c.path("/things/1") : c.path(
              "/things/1",

              query: { page: thing.count, q: "a b" }
            )
          end
        end
      end

      module NameAndCount
        include(Interfacets::Test::ThingFacet)
        view { |thing| render_to(:dom) { |c| c.span("#{thing.name}/#{thing.count}") } }
      end
    end
  end
end
