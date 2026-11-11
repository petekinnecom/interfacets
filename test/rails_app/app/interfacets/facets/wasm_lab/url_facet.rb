# frozen_string_literal: true

module Facets
  module WasmLab
    # Drives the client-side Url channel / Bus#url_for (root_url "/ui" is prepended in mruby).
    class UrlFacet < ApplicationFacet
      view do |lab|
        render_to(:url) do |url|
          url.path(
            lab.pushed,
            query: lab.pushed_query
          ) if lab.pushed.present?
        end

        render_to(:dom) do |d|
          d.div(id: "url-lab") do
            d.div(
              "api_path: #{lab.api_path}",
              id: "api-path"
            )
            d.div(
              "pushed: #{lab.pushed}",
              id: "pushed"
            )
            d.button(
              "Push",
              id: "push-btn",
              onClick: -> { lab.pushed = "/wasm_lab/url/pushed" }
            )
            d.button(
              "Push no slash",
              id: "push-noslash-btn",
              onClick: -> {
                lab.pushed = "wasm_lab/url/noslash/"
              }
            )
            d.button(
              "Push query",
              id: "push-query-btn",
              onClick: -> {
                lab.pushed = "/wasm_lab/url/q"
                lab.pushed_query = { "a" => "1 2", "tags" => ["x", "y"] }
              },
            )
          end
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:pushed)
        accessor(:pushed_query)
      end

      server_entity do
        find do |id, **|
          build(
            self,
            Struct.new(:id, :pushed, :pushed_query).new(id, "", {})
          )
        end
      end
    end
  end
end
