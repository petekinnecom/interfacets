# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_template_integration_test: a facet used as a template for another facet.
    module FacetTemplateIntegration
      class CardFacet
        include(Interfacets::Shared::Facet)

        entity_base do
          accessor(:id)
        end

        view do |entity|
          render_to(
            :dom,
            slots: [:header, :footer]
          ) do |c, args:, slots:|
            c.div(class: "card") do
              if slots.has?(:header)
                c.div(class: "card-header") do
                  slots.render(:header, args[:title])
                end
              end

              c.div(class: "card-body") do
                slots.render(:main)
              end

              if slots.has?(:footer)
                c.div(class: "card-footer") do
                  slots.render(:footer)
                end
              end
            end
          end
        end
      end

      class PageFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        mount(

          facet: Interfacets::Test::FacetTemplateIntegration::CardFacet,

          as: :card,
          type: :reference

        )

        entity_base do
          accessor(:id)
          accessor(:name)
        end

        view do |page|
          render_to(:dom) do |c|
            c.div(class: "page") do
              render(page.card, title: page.name) do |s|
                s.header do |title|
                  c.h1("Title: #{title}")
                end

                c.p("Main Content")

                s.footer do
                  c.button("Footer Action")
                end
              end
            end
          end
        end

        server_entity do
          find do |id, query:|
            build(
              self,
              id: id,
              name: "Alice",
              card: { id: "card-1" }
            )
          end
        end
      end
    end
  end
end
