# frozen_string_literal: true

module Interfacets
  module Test
    InvalidatingEntry = Struct.new(:id, :name)

    # Root store; re-reads its entries from the "db" when reloaded.
    InvalidatingListRecord = Struct.new(:id, :entries, :db) do # rubocop:disable Lint/StructNewOverride
      def reload
        self.entries = db.entries.dup
      end
    end

    InvalidatingDb = Struct.new(:entries) # rubocop:disable Lint/StructNewOverride

    # Removing an entry invalidates the parent (the list), so that the reply
    # reflects the server state after the removal.
    module InvalidatingListFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::BasicRoutable
      )

      class << self
        attr_accessor(:db)
      end

      view do |list|
        render_to(:dom) do |c|
          list.entries.each do |entry|
            c.button(
              "remove #{entry.name}",
              onClick: -> { entry.remove }
            )
            c.div("entry: #{entry.name}")
          end
        end
      end

      entity_base do
        accessor(:id)

        collection(:entries) do
          accessor(:id)
          accessor(:name)
          server_action(:remove, invalidates: :parent)
        end
      end

      server_entity do
        find do |id, **|
          db = InvalidatingListFacet.db
          build(
            self,
            InvalidatingListRecord.new(id, db.entries.dup, db)
          )
        end

        collection(:entries) do
          def remove
            root
              .store
              .db
              .entries
              .delete_if { _1.id == id }
          end
        end
      end
    end

    # Same, but the server entity customises how it reloads (instead of
    # relying on `store.reload`).
    module HookedInvalidatingListFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::BasicRoutable
      )

      class << self
        attr_accessor(:db)
      end

      view do |list|
        render_to(:dom) do |c|
          list.entries.each do |entry|
            c.button(
              "remove #{entry.name}",
              onClick: -> { entry.remove }
            )
            c.div("entry: #{entry.name}")
          end
        end
      end

      entity_base do
        accessor(:id)

        collection(:entries) do
          accessor(:id)
          accessor(:name)
          server_action(:remove, invalidates: :parent)
        end
      end

      server_entity do
        find do |id, **|
          db = HookedInvalidatingListFacet.db
          # a store without #reload: only the hook can refresh it
          build(
            self,
            OpenStruct.new(
              id:,
              entries: db.entries.dup,
              db:
            )
          )
        end

        collection(:entries) do
          def remove
            root
              .store
              .db
              .entries
              .delete_if { _1.id == id }
          end
        end

        def on_invalidate
          store.entries = (
            store
              .db
              .entries
              .dup
          )
        end
      end
    end

    NestedInvalidatingGroup = Struct.new(:label, :entries, :db) do # rubocop:disable Lint/StructNewOverride
      def reload
        self.entries = db.entries.dup
      end
    end

    NestedInvalidatingRoot = Struct.new(:id, :total, :group, :db) do
      def reload
        self.total = db.entries.size
      end
    end

    # root -> group -> entries. Actions on an entry can invalidate the group
    # (its parent), the root, or both; only the invalidated one reloads.
    module NestedInvalidatingFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::BasicRoutable
      )

      class << self
        attr_accessor(:db)
      end

      view do |root|
        render_to(:dom) do |c|
          c.p("total: #{root.total}")
          root
            .group
            .entries
            .each do |entry|
              c.button(
                "parent #{entry.name}",
                onClick: -> { entry.remove_reload_parent }
              )
              c.button(
                "root #{entry.name}",
                onClick: -> { entry.remove_reload_root }
              )
              c.button(
                "both #{entry.name}",
                onClick: -> { entry.remove_reload_both }
              )
              c.div("entry: #{entry.name}")
            end
        end
      end

      entity_base do
        accessor(:id)
        accessor(:total)

        reference(:group) do
          accessor(:label)

          collection(:entries) do
            accessor(:id)
            accessor(:name)
            server_action(
              :remove_reload_parent,
              invalidates: :parent
            )
            server_action(
              :remove_reload_root,
              invalidates: :root
            )
            server_action(
              :remove_reload_both,
              invalidates: ["parent", :root]
            )
          end
        end
      end

      server_entity do
        find do |id, **|
          db = NestedInvalidatingFacet.db
          group = NestedInvalidatingGroup.new("group", db.entries.dup, db)
          build(
            self,
            NestedInvalidatingRoot.new(id, db.entries.size, group, db)
          )
        end

        reference(:group) do
          collection(:entries) do
            def remove_reload_parent
              remove
end
            def remove_reload_root
              remove
end
            def remove_reload_both
              remove
end

            def remove
              root
                .store
                .db
                .entries
                .delete_if { _1.id == id }
            end
          end
        end
      end
    end
  end
end
