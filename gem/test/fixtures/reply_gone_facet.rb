# frozen_string_literal: true

module Interfacets
  module Test
    ReplyGoneEntry = Struct.new(:id, :name)
    ReplyGoneRecord = Struct.new(:id, :entries, :replies) # rubocop:disable Lint/StructNewOverride

    # A list whose entries can be saved or removed. An entry's `after(:save)`
    # counts replies on the list, which stays visible after the entry is gone.
    module ReplyGoneFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::BasicRoutable
      )

      class << self
        attr_accessor(:record)
      end

      view do |list|
        render_to(:dom) do |c|
          c.p(
            "replies=#{list.replies}",
            id: "replies"
          )
          list.entries.each do |entry|
            c.button(
              "save #{entry.name}",
              onClick: -> { entry.save }
            )
            c.button(
              "remove #{entry.name}",
              onClick: -> { list.entries.delete(entry) }
            )
          end
        end
      end

      entity_base do
        accessor(:id)
        accessor(:replies, accepted_by: :client)

        collection(:entries, on_missing: :drop) do
          accessor(:id)
          accessor(:name)
          server_action(:save)
          after(:save) { parent.replies = parent.replies + 1 }
        end
      end

      client_entity do
        def replies
          super || 0
        end
      end

      server_entity do
        find { |id, **| build(self, ReplyGoneFacet.record) }

        collection(:entries) do
          def save
          end
        end
      end
    end
  end
end
