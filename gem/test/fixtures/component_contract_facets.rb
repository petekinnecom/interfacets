# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_component_contract_test: one per rendered component scenario. Event payloads
    # that reach a handler are recorded on the entity (`tags`) and rendered as JSON into #received,
    # since the handler may run in mruby.
    module ComponentContract
      module Recording
        extend(ActiveSupport::Concern)

        included do
          include(Interfacets::Test::ThingFacet)
          entity_base do
            accessor(:tags, accepted_by: :client)
          end
        end
      end

      module CustomComponentWithCallback
        include(Recording)
        view do |thing|
          render_to(:dom) do |c|
            record = ->(e) { thing.tags = (thing.tags || []).dup.push(e) }
            c.div(
              (thing.tags || []).to_json,
              id: "received"
            )
            c.TextField(
              label: "Name",
              value: "alice",
              onChange: record
            ) do
              c.str("child")
            end
          end
        end
      end

      module ValidProps
        include(Recording)
        view do |_thing|
          render_to(:dom) do |c|
            c.TextField(
              label: "Name",
              value: "alice",
              disabled: false,
              style: { color: "red" }
            )
            c.span("ok", id: "s")
          end
        end
      end

      module LabelNumber
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.TextField(label: 42) } }
      end

      module LabelAndJunk
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.TextField(label: 42, junk: true) } }
      end

      module BogusProp
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.TextField(label: "x", bogus: 1) } }
      end

      module BadStyleColor
        include(Recording)
        view { |_thing|
          render_to(:dom) { |c|
            c.TextField(
              label: "x",
              style: { color: 5 }
            )
          }
        }
      end

      module LabelX
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.TextField(label: "x") } }
      end

      module FreeStandardElements
        include(Recording)
        view do |_thing|
          render_to(:dom) do |c|
            c.div("free", whatever: 1)
            c.p("also free")
          end
        end
      end

      module SpanWithBadId
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.span("x", id: 5) } }
      end

      module UnknownComponent
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.Unknown(a: 1) } }
      end

      module UnknownComponentWithRerender
        include(Recording)
        view do |thing|
          render_to(:dom) do |c|
            c.Unknown(a: 1)
            c.button(
              "rerender",
              onClick: -> { thing.count += 1 }
            )
          end
        end
      end

      module NoPropsComponent
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.NoProps(a: 1) } }
      end

      module TextFieldRecordingChange
        include(Recording)
        view do |thing|
          render_to(:dom) do |c|
            record = ->(e) { thing.tags = (thing.tags || []).dup.push(e) }
            c.div(
              (thing.tags || []).to_json,
              id: "received"
            )
            c.TextField(label: "x", onChange: record)
          end
        end
      end

      module ButtonRecordingClick
        include(Recording)
        view do |thing|
          render_to(:dom) do |c|
            record = ->(e) { thing.tags = (thing.tags || []).dup.push(e) }
            c.div(
              (thing.tags || []).to_json,
              id: "received"
            )
            c.button("b", onClick: record)
          end
        end
      end

      module NoEventsAndTextField
        include(Recording)
        view do |_thing|
          render_to(:dom) do |c|
            c.NoEvents(label: "x")
            c.TextField(label: "y", onChange: -> {})
          end
        end
      end

      module TextFieldWithFocus
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.TextField(label: "y", onFocus: -> {}) } }
      end

      module InputRecordingChange
        include(Recording)
        view do |thing|
          render_to(:dom) do |c|
            record = ->(e) { thing.tags = (thing.tags || []).dup.push(e) }
            c.div(
              (thing.tags || []).to_json,
              id: "received"
            )
            c.input(onChange: record)
          end
        end
      end

      module PlainButton
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.button("b") } }
      end

      module DialogWithBadOnClose
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.Dialog(onClose: "not a handler") } }
      end

      module DialogWithOnClose
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.Dialog(onClose: -> {}) } }
      end

      module DialogWithPick
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.Dialog(onPick: -> {}) } }
      end

      module WidgetWithA
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.Widget(a: 1) } }
      end

      module BareWidget
        include(Recording)
        view { |_thing| render_to(:dom, &:Widget) }
      end

      module AnythingComponent
        include(Recording)
        view { |_thing| render_to(:dom) { |c| c.Anything(a: 1) } }
      end
    end
  end
end
