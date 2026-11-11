# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_test.
    module FacetBasics
      Person = Struct.new(
        :id,
        :name,
        :saved,
        :timer_fired
      )

      module TestFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        class << self
          attr_accessor(:db)
        end

        view do |person|
          render_to(:url) do |c|
            c.path(person.api_path)
          end

          render_to(:dom) do |c|
            c.div(
              onClick: ->(e) { person.name = "clicked" }
            ) do
              c.str(person.name)
              # c.str("😅")
            end

            c.button(
              "save",
              onClick: -> { person.save }
            )
            c.button(
              "start_timer",
              onClick: -> { person.setup_timer }
            )

            c.div(
              person.timer_fired ? "Timer fired!" : "Timer not fired"
            )
          end
        end

        client_entity do
          entity_role("client")

          def setup_timer
            channel(:timer).callback(in_ms: 1 * 1000.0) do
              self.timer_fired = true
            end
          end
        end

        entity_base do
          accessor(:id, accepted_by: :client)
          accessor(:name)
          accessor(
            :timer_fired,
            accepted_by: :client
          )

          server_action(:save)
        end

        server_entity do
          find do |id, query:|
            build(
              self,
              Interfacets::Test::FacetBasics::TestFacet.db.fetch(id)
            )
          end

          entity_role("server")

          def save
            store.saved = true
          end
        end
      end
    end
  end
end
