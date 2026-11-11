# frozen_string_literal: true

module Facets
  module Templates
    class CardTemplate < Interfacets::Client::Template
      slot(:header)
      slot(:footer)

      def call(c, slots:, title:, test_id: nil)
        attrs = { className: "card" }
        attrs[:"data-testid"] = test_id if test_id

        c.div(**attrs) do
          if slots.has?(:header)
            c.div(className: "card-header") do
              slots.render(:header, title)
            end
          end

          c.div(className: "card-body") do
            slots.render(:main)
          end

          if slots.has?(:footer)
            c.div(className: "card-footer") do
              slots.render(:footer)
            end
          end
        end
      end
    end

    class LayoutTemplate < Interfacets::Client::Template
      def call(c, slots:)
        c.div(
          className: "layout",
          "data-testid": "layout-template"
        ) do
          slots.render(:main)
        end
      end
    end

    class PanelFacet < ApplicationFacet
      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:label)
      end

      view do |panel|
        render_to(:dom, slots: [:badge]) do |c, args:, slots:|
          c.div(
            className: "panel-facet",
            "data-testid": "mounted-panel"
          ) do
            c.div(className: "panel-header") do
              c.span(
                panel.label,
                className: "panel-label"
              )
              if slots.has?(:badge)
                c.span(className: "panel-badge") do
                  slots.render(:badge, args[:status])
                end
              end
            end

            c.div(className: "panel-content") do
              slots.render(:main)
            end
          end
        end
      end
    end

    class PageFacet < ApplicationFacet
      mount(
        facet: PanelFacet,
        as: :panel,
        type: :reference
      )

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:title)
        accessor(:counter)
      end

      client_entity do
        def increment_counter
          self.counter = (counter || 0) + 1
        end
      end

      view do |page|
        render_to(:url) do |url|
          url.path(page.api_path) if page.api_path
        end

        render_to(:dom) do |c|
          c.div(className: "templates-page") do
            # 1. Nested LayoutTemplate containing CardTemplate with header, implicit main, and
            # interactive footer
            render(LayoutTemplate) do
              render(
                CardTemplate,
                title: page.title,
                test_id: "full-card"
              ) do |s|
                s.header do |title|
                  c.h1("Header: #{title}")
                end

                c.p("Full card main body")
                c.p(
                  "Counter: #{page.counter}",
                  "data-testid": "counter-value"
                )

                s.footer do
                  c.button(
                    "Increment Counter",
                    "data-testid": "increment-btn",
                    onClick: -> { page.increment_counter }
                  )
                end
              end

              # 2. CardTemplate with ONLY implicit main (no header or footer slots provided)
              render(
                CardTemplate,
                title: "Ignored Title",
                test_id: "minimal-card"
              ) do
                c.p("Minimal card body only")
              end
            end

            # 3. Mounted child facet with slots (`render_to(:dom, slots: [:badge])`)
            render(page.panel, status: "Active") do |s|
              s.badge do |status|
                c.strong("Status: #{status}")
              end

              c.p(
                "Mounted panel main slot content"
              )
            end
          end
        end
      end

      server_entity do
        find do |id, query:|
          store = OpenStruct.new(
            id: id || "1",
            title: "Shared Templates Demo",
            counter: 0,
            panel: OpenStruct.new(
              id: "panel-1",
              label: "System Panel"
            )
          )
          build(self, store)
        end
      end
    end
  end
end
