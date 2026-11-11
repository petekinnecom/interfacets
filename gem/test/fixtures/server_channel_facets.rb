# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_server_channel_test.
    module ServerChannel
      module ResultFacet
        include(Interfacets::Shared::Facet)

        view do |r|
          render_to(:dom) { |c| c.h2("result: #{r.text}") }
        end

        entity_base do
          accessor(:text, accepted_by: :client)
        end
      end

      module StartFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |s|
          render_to(:url) { |c| c.path(s.api_path) }
          render_to(:dom) do |c|
            c.h1("start #{s.term}")
            c.button("go", onClick: -> { s.go })
            c.button("stay", onClick: -> { s.stay })
          end
        end

        entity_base do
          accessor(:term)
          server_action(:go)
          server_action(:stay)
        end

        server_entity do
          find { |id, query:| build(self, { term: "t-#{id}" }) }

          def go
            # Render a different facet in response to this action.
            channel.render(
              Interfacets::Test::ServerChannel::ResultFacet,
              { text: "found #{term}" }
            )
          end

          def stay
            store.term = "stayed"
          end
        end
      end
    end
  end
end
