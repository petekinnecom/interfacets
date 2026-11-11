# frozen_string_literal: true

module Facets
  module Navigation
    class ItemsIndexFacet < ApplicationFacet
      view do |index|
        render_to(:url) do |url|
          url.state.delete(:urlSpec)
          if index.url_tab && !index.url_tab.empty?
            url.path(
              index.api_path,
              query: { tab: index.url_tab }
            )
            if url.state[:urlSpec] && url.state[:urlSpec][:url] &&
               url.state[:urlSpec][:url][0] != "/"
              url.state[:urlSpec][:url] = "/#{url.state[:urlSpec][:url]}"
            end
          end
          if url.state[:renderUrlSpec] && url.state[:renderUrlSpec][:url] &&
             url.state[:renderUrlSpec][:url][0] != "/"
            url.state[:renderUrlSpec][:url] = "/#{url.state[:renderUrlSpec][:url]}"
          end
        end

        render_to(:dom) do |c|
          c.div(
            id: "items-index",
            "data-testid": "items-index"
          ) do
            c.h1("Items Index")

            c.p(
              "Filter: #{index.filter.nil? || index.filter.empty? ? 'all' : index.filter}",

              "data-testid": "current-filter"
            )
            c.p(
              "Tab: #{index.url_tab.nil? || index.url_tab.empty? ? 'default' : index.url_tab}",

              "data-testid": "current-tab"
            )

            c.div(id: "spa-links") do
              c.a(
                "View Item 42 Link",
                href: "/ui/nav/item/42",
                "data-testid": "link-item-42"
              )
            end

            c.div(id: "programmatic-nav") do
              c.button(
                "Navigate to Item 99",
                "data-testid": "btn-navigate-item-99",
                onClick: -> { channel(:url).navigate("/nav/item/99") }
              )
              c.button(
                "Render Item 77",
                "data-testid": "btn-render-item-77",
                onClick: -> { channel(:url).render("/nav/item/77") }
              )
              c.button(
                "Filter Active",
                "data-testid": "btn-filter-active",
                onClick: -> {
                  channel(:url).navigate(
                    "/nav/items",
                    query: { filter: "active" }
                  )
                }
              )
              c.button(
                "Set Tab Archived (url.path)",
                "data-testid": "btn-tab-archived",
                onClick: -> { index.url_tab = "archived" }
              )
            end
          end
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:filter, accepted_by: :client)
        accessor(:url_tab)
      end

      client_entity do
      end

      server_entity do
        find do |id, query:|
          filter_val = query["filter"] || query[:filter] || ""
          tab_val = query["tab"] || query[:tab] || ""
          store = OpenStruct.new(
            id: id || "index",
            filter: filter_val,
            url_tab: tab_val
          )
          build(self, store)
        end
      end
    end
  end
end
