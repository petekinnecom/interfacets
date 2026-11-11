# frozen_string_literal: true

module Facets
  module Navigation
    class ItemShowFacet < ApplicationFacet
      view do |item|
        render_to(:url) do |url|
          url.state.delete(:urlSpec)
          if url.state[:renderUrlSpec] && url.state[:renderUrlSpec][:url] &&
             url.state[:renderUrlSpec][:url][0] != "/"
            url.state[:renderUrlSpec][:url] = "/#{url.state[:renderUrlSpec][:url]}"
          end
        end

        render_to(:dom) do |c|
          c.div(
            id: "item-show",
            "data-testid": "item-show"
          ) do
            c.h1(
              "Item #{item.id}",
              "data-testid": "item-heading"
            )
            c.p(
              "Details for #{item.name}",
              "data-testid": "item-details"
            )

            c.div(id: "item-actions") do
              c.a(
                "Back to Items Link",
                href: "/ui/nav/items",
                "data-testid": "link-back-items"
              )
              c.button(
                "Back to Items via url.navigate",
                "data-testid": "btn-back-items",
                onClick: -> { channel(:url).navigate("/nav/items") }
              )
            end
          end
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:name, accepted_by: :client)
      end

      client_entity do
      end

      server_entity do
        find do |id, query:|
          store = OpenStruct.new(
            id: id.to_s,
            name: "Item #{id}"
          )
          build(self, store)
        end
      end
    end
  end
end
