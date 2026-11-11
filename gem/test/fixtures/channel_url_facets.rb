# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_channel_url_test.
    module ChannelUrl
      module UrlFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |page|
          render_to(:url) do |c|
            case page.mode
            when "query" then c.path(
              "search",
              query: { q: "a b", page: 2 }
            )
            when "empty_query" then c.path("search", query: {})
            when "redirect" then c.redirect("/elsewhere", query: { x: 1 })
            when "absolute" then c.path("/abs/path")
            else c.path(page.api_path)
            end
          end

          render_to(:dom) do |c|
            c.h1("mode=#{page.mode}")
            c.button(
              "to_query",
              onClick: -> { page.mode = "query" }
            )
          end
        end

        entity_base do
          accessor(:mode, accepted_by: :client)
        end

        server_entity do
          find do |id, query:|
            build(self, { mode: id })
          end
        end
      end
    end
  end
end
