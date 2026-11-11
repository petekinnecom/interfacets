# frozen_string_literal: true

module Interfacets
  module Test
    Person = Struct.new(:id, :name, :saved)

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
          c.span(
            person.changed? ? "dirty" : "clean"
          )

          if person.errors.visible_for?(:name)
            c.p(id: "error-msg") do
              c.str(person.errors[:name].first)
            end
          end

          c.div(
            onClick: ->(_e) { person.name = "clicked" }
          ) do
            c.str(person.name)
          end

          c.button(
            "empty_name",
            onClick: -> { person.name = "" }
          )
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

        validates(:name, presence: true)

        server_action(:save)
      end

      server_entity do
        find do |id, query:|
          build(self, TestFacet.db.fetch(id))
        end

        def save
          store.saved = true
        end
      end
    end
  end
end
