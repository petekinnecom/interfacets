# frozen_string_literal: true

module Interfacets
  module Test
    # Shared plumbing for facet fixtures that render a single `Thing`.
    #
    #   module MyFacet
    #     include Interfacets::Test::ThingFacet
    #     view { |thing| render_to(:dom) { |c| c.span(thing.name) } }
    #   end
    #
    # Routes /things/:id (see FacetUiHarness#build_ui). The store is a `Thing` taken from
    # `Things.db`.
    module Things
      Thing = Struct.new(
        :id,
        :name,
        :count, # rubocop:disable Lint/StructNewOverride
        :saved,
        :tag,
        :tags,
        :meta
      )

      class << self
        # { "1" => Thing } on the server side; set by FacetUiHarness#build_ui.
        attr_accessor(:db)

        def thing(id: "1", name: "alice", count: 0, saved: nil, tag: nil, tags: nil, meta: nil)
          Thing.new(
            id,
            name,
            count,
            saved,
            tag,
            tags,
            meta
          )
        end
      end
    end

    module ThingFacet
      extend(ActiveSupport::Concern)

      included do
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        entity_base do
          accessor(:id, accepted_by: :client)
          accessor(:name, accepted_by: :client)
          accessor(:count, accepted_by: :client)
          server_action(:save)
        end

        server_entity do
          find do |id, query:|
            build(self, Things.db.fetch(id))
          end

          def save
            store.saved = true
          end
        end
      end
    end
  end
end
