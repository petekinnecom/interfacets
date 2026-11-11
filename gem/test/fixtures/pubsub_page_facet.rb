# frozen_string_literal: true

module Interfacets
  module Test
    PubsubItemRecord = Struct.new(:id, :title, :status)
    PubsubChildRunRecord = Struct.new(:run_id)
    PubsubParentStore = Struct.new(
      :id,
      :page_id,
      :title,
      :child_run,
      :items
    )
    PubsubPageRecord = Struct.new(
      :id,
      :page_id,
      :title,
      :active_run_id,
      :items
    )

    module PubsubChildRunFacet
      include(Interfacets::Shared::Facet)

      view do |run|
        if Interfacets::Shared::Utils.present?(run.run_id)
          channel(:pubsub) do |c|
            c.listen("backup_run:#{run.run_id}")
          end
        end

        render_to(:dom) do |c|
          c.div("Run: #{run.run_id || 'none'}")
        end
      end

      entity_base do
        accessor(:run_id)
      end
    end

    module PubsubPageFacet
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
        as: :child_run,
        type: :reference,
        facet: PubsubChildRunFacet
      )

      view do |page|
        # 1. Block form via channel(:pubsub)
        channel(:pubsub) do |c|
          c.listen("hub:page:#{page.page_id}")
        end

        # 2. Inline form via channel(:pubsub).listen(...)
        channel(:pubsub).listen("global:announcements")

        # 3. render_to(:pubsub) form
        render_to(:pubsub) do |c|
          c.listen("extra:#{page.page_id}")
        end

        render_to(:dom) do |c|
          render(page.child_run) if page.child_run

          c.h1(page.title)
          c.button(
            "Switch Run",
            onClick: -> { page.child_run.run_id = "99" },
          )
          c.button(
            "Clear Run",
            onClick: -> { page.child_run.run_id = "" },
          )
          c.button(
            "Edit Title Locally",
            onClick: -> { page.title = "Local Dirty Title" },
          )
          c.button(
            "Add Draft Item",
            onClick: -> {
              page.items.build(
                id: nil,
                title: "Draft Item",
                status: "draft"
              )
            },
          )

          page.items.each do |item|
            c.div("#{item.title}:#{item.status}")
          end
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:page_id)
        accessor(:title)
        protect_during_patch(:title)

        collection(:items) do
          accessor(:id)
          accessor(:title)
          accessor(:status)
        end

        server_action(:save)
      end

      server_entity do
        find do |id, **|
          record = PubsubPageFacet.db.fetch(id)
          build(
            self,
            PubsubParentStore.new(
              record.id,
              record.page_id,
              record.title,
              PubsubChildRunRecord.new(record.active_run_id),
              record.items.map { |i| PubsubItemRecord.new(i.id, i.title, i.status) },
            ),
          )
        end

        def save
        end
      end
    end
  end
end
