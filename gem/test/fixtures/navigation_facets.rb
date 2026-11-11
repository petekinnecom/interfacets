# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_navigation_integration_test.
    module Navigation
      module ItemIndexFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |_index|
          render_to(:dom) do |c|
            c.h1("Item Index")
            c.button(
              "View Item 42 via url.render",
              onClick: -> { channel(:url).render("/item/42") },
            )
            c.button(
              "View Item 42 via url.navigate",
              onClick: -> { channel(:url).navigate("/item/42") },
            )
          end
        end

        entity_base do
          accessor(:title)
        end

        server_entity do
          find do |_id, **|
            build(
              self,
              id: nil,
              title: "Item Index"
            )
          end
        end
      end

      module ItemShowFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |item|
          render_to(:dom) do |c|
            c.h1(
              "Item #{item.id}: #{item.name}"
            )
            c.button(
              "Back to Index",
              onClick: -> { channel(:url).render("/items") },
            )
          end
        end

        entity_base do
          accessor(:id)
          accessor(:name)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              id: id.to_i,
              name: "Widget #{id}"
            )
          end
        end
      end
    end
  end
end
