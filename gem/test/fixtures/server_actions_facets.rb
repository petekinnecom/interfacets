# frozen_string_literal: true

module Interfacets
  module Test
    # Facets for facet_server_actions_test.
    module ServerActions
      Rec = Struct.new(

        :id,

        :name,

        :secret,

        :count, # rubocop:disable Lint/StructNewOverride

        :message,

        :saved_name,

        :saves,

        :draft,
        :after_count

      )

      # Facet exercising accepted_by, after actions, data return, flash message,
      # and client-side action override.
      module ActionsFacet
        include(Interfacets::Shared::Facet)
        include(
          Interfacets::Shared::BasicRoutable
        )

        class << self
          attr_accessor(:db, :finds)
        end

        view do |rec|
          render_to(:dom) do |c|
            c.p("name=#{rec.name}", id: "name")
            c.p(
              "secret=#{rec.secret}",
              id: "secret"
            )
            c.p(
              "count=#{rec.count}",
              id: "count"
            )
            c.p(
              "message=#{rec.message}",
              id: "message"
            )
            c.p(
              "saving=#{rec.saving.inspect}",
              id: "saving"
            )
            c.p(
              "after=#{rec.after_count.inspect}",
              id: "after"
            )
            c.p(
              "loaded=#{rec.loaded.inspect}",
              id: "loaded"
            )
            c.p(
              "trail=#{rec.after_trail.inspect}",
              id: "trail"
            )
            c.p(
              "after_ivar=#{rec.after_ran.inspect}",
              id: "after_ivar"
            )
            c.p(
              "draft=#{rec.draft}",
              id: "draft"
            )
            c.p(
              "client_note=#{rec.client_note.inspect}",
              id: "client_note"
            )
            c.p(
              "saving_flag=#{rec.saving_flag.inspect}",
              id: "saving_flag"
            )

            c.button(
              "set_draft",
              onClick: -> { rec.draft = "client-draft" }
            )
            c.button(
              "rename",
              onClick: -> { rec.name = "client-name" }
            )
            c.button(
              "tamper",
              onClick: -> {
                rec.secret = "client-secret"
                rec.count = 999
              }
            )
            c.button(
              "save",
              onClick: -> { rec.save }
            )
            c.button(
              "save_twice",
              onClick: -> { rec.touch }
            )
            c.button(
              "save_marked",
              onClick: -> { rec.save_marked }
            )
            c.button(
              "flag_and_save",
              onClick: -> { rec.flag_and_save }
            )
          end
        end

        client_entity do
          attr_accessor(
            :saving,
            :after_ran,
            :client_note
          )
          accessor(:after_trail)
          accessor(:loaded)

          after(:hydrate) { self.loaded = (loaded || 0) + 1 }

          # Client-only state: declared in client_entity, so never sent to the
          # server, but kept in the per-id client store.
          accessor(:saving_flag)

          def flag_and_save
            self.saving_flag = true
            save
          end

          after(:save) do
            self.after_ran = (after_ran || 0) + 1
            self.after_count = (after_count || 0) + 1
            self.saving = false
          end

          after(:save) { self.after_trail = "#{after_trail}b" }

          # no longer a hook: only after(:touch) runs on the reply to touch
          def after_touch
            self.after_trail = "METHOD-CALLED"
          end

          def save_marked
            self.client_note = "before-submit"
            super
          end
        end

        entity_base do
          accessor(:id)
          accessor(:name)
          accessor(:after_count)
          accessor(:draft, accepted_by: :server)
          # accepted_by names the role that RECEIVES the value: the server ignores
          # client-sent values for these (client-accepted); the client ignores
          # server-sent values for draft (server-accepted)
          accessor(:secret, accepted_by: :client)
          accessor(:count, accepted_by: :client)
          accessor(:message, accepted_by: :client)

          server_action(:save)
          server_action(:touch)
          server_action(:save_marked)
        end

        server_entity do
          find do |id, query:|
            (Interfacets::Test::ServerActions::ActionsFacet.finds ||= []) << [id, query]
            build(
              self,
              Interfacets::Test::ServerActions::ActionsFacet.db.fetch(id)
            )
          end

          def save
            store.saved_name = name
            store.secret = "server-secret-#{secret}"
            store.count = (store.count || 0) + 1
            store.message = "Saved #{name}!"
            store.draft = "server-draft"
          end

          def touch
            store.saves = (store.saves || 0) + 1
          end

          def save_marked
            store.saved_name = "marked:#{name}"
          end
        end
      end
    end
  end
end
