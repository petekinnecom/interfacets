# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for changeset_test.
    module ChangesetUi
      PersonRecord = Struct.new(:id, :name, :saved)

      module ChangesetUiFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        class << self
          attr_accessor(:db)
        end

        view do |person|
          render_to(:dom) do |c|
            if person.changed?
              c.span("dirty")
            else
              c.span("clean")
            end

            c.div(
              onClick: ->(_e) { person.name = "clicked" }
            ) do
              c.str(person.name)
            end

            c.button(
              "revert",
              onClick: -> { person.changeset.revert! }
            )
            c.button(
              "save",
              onClick: -> { person.save }
            )
          end
        end

        client_entity do
          entity_role("client")
        end

        entity_base do
          accessor(:id, accepted_by: :client)
          accessor(:name)

          server_action(:save)
        end

        server_entity do
          find do |id, **|
            build(
              self,
              Interfacets::Test::ChangesetUi::ChangesetUiFacet.db.fetch(id)
            )
          end

          def save
            store.name = name
            store.saved = true
          end
        end
      end
    end
  end
end
