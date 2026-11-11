# frozen_string_literal: true

module Facets
  module Channels
    class ChildRunFacet < ApplicationFacet
      view do |run|
        if Interfacets::Shared::Utils.present?(run.run_id)
          channel(:pubsub) do |c|
            c.listen("backup_run:#{run.run_id}")
          end
        end

        render_to(:dom) do |c|
          c.div(id: "child-run") do
            c.str(
              "Run: #{Interfacets::Shared::Utils.presence(run.run_id) || 'none'}"
            )
          end
        end
      end

      entity_base do
        accessor(:run_id)
      end
    end

    class LiveFacet < ApplicationFacet
      class << self
        attr_accessor(:db)

        def reset_db!
          @db = {
            "1" => {
              id: "1",
              page_id: "debug/backups",
              title: "Backups Page",
              status: "idle",
              active_run_id: "42",
              items: [
                { id: "10", title: "Daily Backup", status: "running" },
              ],
            },
          }
        end
      end

      mount(
        as: :child_run,
        type: :reference,
        facet: ChildRunFacet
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

          c.h1(id: "page-title") do
            c.str(page.title)
          end

          c.div(id: "page-id") do
            c.str(page.page_id)
          end

          c.div(id: "page-status") do
            c.str(page.status)
          end

          c.div(id: "timer-status") do
            c.str(page.timer_status)
          end

          c.button(
            "Start Timer",
            id: "start-timer-btn",
            onClick: -> {
              page.timer_status = "Waiting..."
              channel(:timer).callback(in_ms: 150) do
                self.timer_status = "Timer Fired!"
              end
            },
          )

          c.button(
            "Switch Run",
            id: "switch-run-btn",
            onClick: -> { page.child_run.run_id = "99" },
          )

          c.button(
            "Clear Run",
            id: "clear-run-btn",
            onClick: -> { page.child_run.run_id = "" },
          )

          c.button(
            "Switch Page Topic",
            id: "switch-page-btn",
            onClick: -> { page.page_id = "debug/restores" },
          )

          c.button(
            "Edit Title Locally",
            id: "edit-title-btn",
            onClick: -> { page.title = "Local Dirty Title" },
          )

          c.div do
            c.input(
              id: "title-input",
              value: page.title,
              onChange: ->(val) { page.title = val },
            )
          end

          c.button(
            "Add Draft Item",
            id: "add-draft-btn",
            onClick: -> {
              page.items.build(
                id: nil,
                title: "Draft Item",
                status: "draft"
              )
            },
          )

          c.div(id: "items-list") do
            page.items.each do |item|
              c.div(className: "channel-item") do
                c.str("#{item.title}:#{item.status}")
              end
            end
          end
        end
      end

      entity_base do
        accessor(:id, accepted_by: :client)
        accessor(:page_id)
        accessor(:title)
        accessor(:status)
        accessor(:timer_status)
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
          LiveFacet.reset_db! unless LiveFacet.db
          record_id = Interfacets::Shared::Utils.presence(id) || "1"
          record = LiveFacet.db.fetch(record_id)

          item_struct = Struct.new(:id, :title, :status)
          run_struct = Struct.new(:run_id)
          store_struct = Struct.new(
            :id,
            :page_id,
            :title,
            :status,
            :timer_status,
            :child_run,

            :items
          )

          build(
            self,
            store_struct.new(
              record[:id],
              record[:page_id],
              record[:title],
              record[:status],
              "Idle",
              run_struct.new(record[:active_run_id]),
              record[:items].map {
                item_struct.new(
                  _1[:id],
                  _1[:title],
                  _1[:status]
                )
              },
            ),
          )
        end

        def save
        end
      end
    end
  end
end
