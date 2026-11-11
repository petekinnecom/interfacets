# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_router_basic_test.
    module RouterBasic
      class << self
        # [[id, query], ...] recorded by PageFacet's `find` on the server side.
        attr_accessor(:calls)
      end

      module PageFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |page|
          render_to(:url) { |c| c.path(page.api_path) }
          render_to(:dom) do |c|
            c.h1(
              "#{page.title} id=#{page.page_id.inspect}"
            )
          end
        end

        entity_base do
          accessor(:title, accepted_by: :client)
          accessor(:page_id, accepted_by: :client)
        end

        server_entity do
          find do |id, query:|
            (Interfacets::Test::RouterBasic.calls ||= []) << [id, query]
            # a Hash store is wrapped for you (OpenStruct)
            build(
              self,
              { title: "page", page_id: id }
            )
          end
        end
      end

      module OtherFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        view do |page|
          render_to(:url) { |c| c.path(page.api_path) }
          render_to(:dom) { |c|
            c.h1(
              "other id=#{page.page_id.inspect}"
            )
          }
        end

        entity_base do
          accessor(:page_id, accepted_by: :client)
        end

        server_entity do
          find { |id, query:| build(self, { page_id: id }) }
        end
      end
    end
  end
end
