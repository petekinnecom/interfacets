# frozen_string_literal: true

module Interfacets
  module Test
    # Facet for facet_validation_engine_test. It lives in a fixture (an asset path) so the same
    # facet runs on the inline bus and in mruby.
    #
    # What a test renders is chosen by name: the test sets `ValidationEngineFacets.plan` (server
    # side) and the entity carries it to the client, whose view dispatches on it. State the old
    # closures captured (a "clicked" flag) lives on the entity instead and is rendered into the DOM.
    module ValidationEngineFacets
      class << self
        # Server-side: name of the plan the view renders; set per test.
        attr_accessor(:plan)
      end

      module WidgetFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |widget|
          render_to(:dom) do |c|
            case widget.plan
            when "card_valid" then c.Card(title: "Hi", size: "lg")
            when "card_title_only" then c.Card(title: "ok")
            when "div_plain" then c.div(
              "hello",
              class: "anything",
              "data-x": 1
            )
            when "section_plain" then c.section("x", whatever: true)
            when "mystery_title" then c.Mystery(title: 123)
            when "mystery" then c.Mystery(a: 1)
            when "card_wrong_type" then c.Card(title: 42)
            when "card_enum" then c.Card(size: "xl")
            when "card_bogus" then c.Card(title: "ok", bogus: 1)
            when "button_reset" then c.button("go", type: "reset")
            when "no_props" then c.NoProps(a: 1)
            when "card_pick"
              c.Card(
                title: "x",
                onPick: ->(_e) { widget.clicked = "picked" }
              )
              c.span(
                widget.clicked.to_s,
                id: "state"
              )
            when "card_no_event_schema" then c.Card(title: "x", onPick: ->(_e) {})
            when "card_event_string" then c.Card(onPick: "not an event")
            when "div_click"
              c.div(
                "d",
                onClick: ->(_e) { widget.clicked = true }
              )
              c.span(
                widget.clicked.to_s,
                id: "state"
              )
            when "button_click"
              c.button(
                "go",
                type: "button",
                onClick: ->(_e) { widget.clicked = true }
              )
              c.span(
                widget.clicked.to_s,
                id: "state"
              )
            end
          end
        end

        entity_base do
          accessor(:id)
          accessor(:clicked)
          accessor(:plan)
        end

        client_entity do
          entity_role("client")
        end

        server_entity do
          entity_role("server")

          find do |_id, _query = nil|
            build(
              self,
              OpenStruct.new(
                id: "1",
                clicked: false,
                plan: Interfacets::Test::ValidationEngineFacets.plan
              )
            )
          end
        end
      end
    end
  end
end
