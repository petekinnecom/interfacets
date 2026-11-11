# frozen_string_literal: true

module Interfacets
  module Test
    BoardOwnerRecord = Struct.new(:name, :email)
    BoardItemRecord = Struct.new(:id, :title, :status)
    BoardRecord = Struct.new(
      :id,
      :title,
      :note,
      :owner,
      :items
    )

    # A facet that exercises server-pushed state merging (patches and
    # refreshes): protected + unprotected fields, a mounted reference, and a
    # collection that can hold unsaved drafts.
    module BoardOwnerFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::Refreshable
      )

      view do |owner|
        render_to(:dom) do |c|
          c.span(
            "Owner: #{owner.name} (#{owner.email})"
          )
          c.small(
            "owner_refreshes=#{owner.refresh_count.to_i}"
          )
        end
      end

      client_entity do
        accessor(:refresh_count)
        after(:refresh) { self.refresh_count = refresh_count.to_i + 1 }
      end

      entity_base do
        accessor(:name)
        accessor(:email)
        protect_during_patch(:name)
      end
    end

    module RefreshBoardFacet
      include(Interfacets::Shared::Facet)
      include(
        Interfacets::Shared::BasicRoutable
      )
      include(
        Interfacets::Shared::Refreshable
      )

      class << self
        attr_accessor(:db)
      end

      mount(
        as: :owner,
        type: :reference,
        facet: BoardOwnerFacet
      )

      view do |board|
        channel(:pubsub).listen("board:#{board.id}")

        render_to(:dom) do |c|
          render(board.owner) if board.owner

          c.h1(board.title)
          c.em(
            "refreshes=#{board.refresh_count.to_i}"
          )
          c.p(board.note)

          c.button(
            "Edit Title",
            onClick: -> { board.title = "Local Title" }
          )
          c.button(
            "Edit Note",
            onClick: -> { board.note = "Local Note" }
          )
          c.button(
            "Refresh Owner",
            onClick: -> { board.owner.refresh }
          )
          c.button(
            "Edit Owner Name",
            onClick: -> { board.owner.name = "Local Owner" }
          )
          c.button(

            "Edit First Item",

            onClick: -> {
              board
                .items
                .first
                .title = "Local Item"
            }

          )
          c.button(

            "Add Draft Item",

            onClick: -> {
              board.items.build(
                id: nil,
                title: "Draft",
                status: "draft"
              )
            }

          )
          c.button(
            "Add Draft First",
            onClick: -> {
              board.items.build(
                id: nil,
                title: "Draft",
                status: "draft"
              )
              board.items.unshift(board.items.pop)
            },
          )
          c.button(
            "Lock Note",
            onClick: -> { board.note_locked = true }
          )
          c.button(
            "Save",
            onClick: -> { board.save }
          )

          board.items.each do |item|
            c.div("#{item.title}:#{item.status}")
          end
        end
      end

      client_entity do
        accessor(:refresh_count)
        after(:refresh) { self.refresh_count = refresh_count.to_i + 1 }
      end

      entity_base do
        accessor(:id)
        accessor(:title)
        accessor(:note)
        protect_during_patch(:title)

        # a custom rule: the note ignores pushed values while it is locked
        merge(:note, :patch) do |entity, server_val|
          entity.note = server_val unless entity.respond_to?(:note_locked) && entity.note_locked
        end

        collection(:items) do
          accessor(:id)
          accessor(:title)
          accessor(:status)
          protect_during_patch(:title)
        end

        server_action(:save)
      end

      client_entity do
        attr_accessor(:note_locked)
      end

      server_entity do
        find do |id, **|
          build(
            self,
            RefreshBoardFacet.db.fetch(id)
          )
        end

        def save
        end
      end
    end
  end
end
