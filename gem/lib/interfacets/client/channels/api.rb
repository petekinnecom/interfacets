# frozen_string_literal: true

module Interfacets
  module Client
    module Channels
      class Api
        include(Channels::Base)

        class Builder
          attr_accessor(:request, :entity, :pending)

          def submit(meth, nesting: )
            raise(
              "only one submission per action"
            ) if request

            System.logger.debug("submitting #{meth}")

            request_id = SecureRandom.uuid

            # The server replies with the id of this serialized event as `in_reply_to`.
            payload = (
              Shared::Entities::Bus
                .new(entity:)
                .serialize(
                  to: "server",
                  action: meth,
                  nesting:
                )
            )
            pending[payload.fetch(:id)] = nesting

            self.request = {
              url: (
                if entity.respond_to?(:api_path)
                  Client::System.current_bus.url_for(entity.api_path)
                end
              ),
              method: "put",
              body: {
                event: {
                  id: request_id,
                  type: "interfacets:api:submit",
                  payload: payload,
                },
              },
            }
          end
        end

        type("interfacets:api")

        def prepare(entity)
          # must persist builder here
          # probably all channels need to persist their
          # builder. Because the bus calls "handle" before
          # the "prepare" call. Perhaps these should be
          # reversed?
          @builder ||= Builder.new.tap { _1.pending = pending }
          builder.entity = entity
        end

        # Request id -> nesting of the entity the request was sent from. A reply
        # is only processed if it answers a pending request; the entry is
        # consumed by the reply. The page's own hydrate is registered at boot.
        def pending
          @pending ||= {}
        end

        def expect_reply(id, nesting: ["root"])
          pending[id] = nesting
        end

        def builder(stream = "default")
          @builder
        end

        def result
          {
            streams: {
              default: builder.request,
            },
          }.tap { builder.request = nil }
        end

        def handle(event:, entity:, build_entity:)
          facet_name = event.fetch("facet")
          action = event["action"] || event.dig("payload", "action")
          extracted_nesting = event["nesting"] || event.dig("payload", "nesting") || ["root"]
          in_reply_to = event["in_reply_to"] || event.dig("payload", "in_reply_to")

          if in_reply_to
            request_nesting = pending.delete(in_reply_to)
            if request_nesting.nil?
              System.logger.debug(
                "ignoring reply to unknown request #{in_reply_to}"
              )
              return
            end
            if entity && entity.entity_at(request_nesting).nil?
              System.logger.debug(
                "ignoring reply to #{in_reply_to}: its entity no longer exists"
              )
              return
            end
          end

          if patch_action?(
            entity,
            action,
            extracted_nesting,
            reply: !in_reply_to.nil?
          )
            patch_event = build_patch_event(
              event,
              entity:,
              action:,
              nesting: extracted_nesting,

              in_reply_to:
            )

            Shared::Entities::Bus
              .new(entity:)
              .handle(event: patch_event)
          else
            # The root's id is echoed in `root_id`; server-initiated events carry
            # it as the root's own attribute instead.
            id = event.dig("payload", "root_id") ||
              event.dig(
                "payload",
                "payload",
                "attributes",
                "internal_entity_id"
              )

            entity = build_entity.call(facet_name, id)

            Shared::Entities::Bus
              .new(entity:)
              .handle(
                event: event.fetch("payload")
              )
          end
        end

        private

        # Patch-like events are applied to the live entity, so that its
        # local (dirty) state survives.
        def build_patch_event(event, entity:, action:, nesting:, in_reply_to:)
          payload = event["payload"]

          if payload.is_a?(Hash) && payload.key?("attributes")
            wrap_patch(
              event,
              entity:,
              action:,
              nesting:,
              in_reply_to:,
              payload:
            )
          elsif payload.is_a?(Hash) && payload.key?("payload")
            payload
          else
            wrap_patch(
              event,
              entity:,
              action:,
              nesting:,
              in_reply_to:,

              payload: { "attributes" => payload || {} }
            )
          end
        end

        def wrap_patch(event, entity:, action:, nesting:, in_reply_to:, payload:)
          {
            "id" => SecureRandom.uuid,
            "from" => event["from"] || "server",
            "to" => event["to"] || entity.entity_role.to_s,
            "nesting" => nesting,
            "action" => action,
            "in_reply_to" => in_reply_to,
            "payload" => payload,
          }.compact
        end

        def patch_action?(entity, action, nesting, reply:)
          return false unless entity

          target = (nesting.is_a?(Array) && entity.entity_at(nesting)) || entity
          spec = target.class.actions[action.to_s]
          spec = spec.for_reply if reply && spec
          spec&.patch? || false
        end
      end
    end
  end
end
