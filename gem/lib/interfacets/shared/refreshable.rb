# frozen_string_literal: true

module Interfacets
  module Shared
    # Opt-in: lets a facet pull fresh state from the server without losing the
    # user's in-flight work, and wires that up to pubsub messages.
    #
    #   class ApplicationFacet
    #     include Interfacets::Shared::Facet
    #     def self.inherited(mod)
    #       mod.include(Interfacets::Shared::Refreshable)
    #     end
    #   end
    #
    # Adds:
    # - a `refresh` server action. The request carries no attributes (so it
    #   cannot clobber server state with stale client state); the server
    #   replies with a `refresh` event carrying `in_reply_to`, which the client merges as a patch
    #   (nothing is checkpointed, so dirty fields stay dirty and
    #   `protect_during_patch` / `merge(attr, :patch)` rules apply).
    # - a client `on_pubsub(topic:, data:)` handler: a message carrying
    #   `"attributes"` (or a full patch envelope as built by
    #   `Server::Api#patch`) is merged as a patch; any other message is a
    #   signal and triggers `refresh`. Override `on_pubsub` to do something
    #   else.
    module Refreshable
      extend(ActiveSupport::Concern)

      module ClientMethods
        def on_pubsub(topic:, data:)
          event = refreshable_patch_event(data)

          if event
            Shared::Entities::Bus.new(entity: self).handle(event:)
          else
            refresh
          end
        end

        private

        def refreshable_patch_event(data)
          return nil unless data.is_a?(Hash)

          envelope = data["payload"]
          if envelope.is_a?(Hash) && envelope.key?("action") && envelope["payload"].is_a?(Hash)
            envelope
          elsif data["attributes"].is_a?(Hash)
            {
              "id" => SecureRandom.uuid,
              "from" => "server",
              "to" => entity_role.to_s,
              "nesting" => data["nesting"] || ["root"],
              "action" => "patch",
              "payload" => { "attributes" => data["attributes"] },
            }
          end
        end
      end

      included do
        entity_base do
          server_action(
            :refresh,
            only_if_valid: false,
            stateless: true,
            reply: { patch: true }
          )
        end

        # The reply is the server entity as loaded for the request.
        server_entity do
          def refresh
          end
        end

        client_entity do
          include(
            Interfacets::Shared::Refreshable::ClientMethods
          )
        end
      end
    end
  end
end
