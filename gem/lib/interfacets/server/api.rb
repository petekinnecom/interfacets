# frozen_string_literal: true

module Interfacets
  module Server
    class Api
      attr_reader(:entity, :name, :registry)
      def initialize(entity:, name:, registry:)
        @entity = entity
        @name = name
        @registry = registry
      end

      def handle(event)
        Shared::Entities::Bus
          .new(entity:)
          .handle(event:)

        if entity.channel.rendered?
          entity.channel.render_facet(in_reply_to: event.fetch("id"))
        else
          emit(
            event.fetch("action"),
            nesting: event.fetch("nesting"),

            in_reply_to: event.fetch("id"),
            root_id: event["root_id"]
          )
        end
      end

      def render(in_reply_to: SecureRandom.uuid)
        emit(
          "hydrate",
          nesting: ["root"],
          in_reply_to:
        )
      end

      def patch(nesting: ["root"], attributes: nil)
        norm_nesting = Shared::Entities::Bus.validate_nesting!(nesting)
        if attributes
          {
            facet: name,
            payload: {
              id: SecureRandom.uuid,
              from: :server,
              to: "client",
              nesting: norm_nesting,
              action: "patch",
              payload: {
                attributes:
              }
            }
          }
        else
          emit("patch", nesting: norm_nesting)
        end
      end

      private

      def emit(action, nesting:, in_reply_to: nil, root_id: nil)
        {
          facet: name,
          payload: (
            Shared::Entities::Bus
              .new(entity:)
              .serialize(
                to: "client",
                action:,
                nesting:,
                in_reply_to:,
                root_id:
              )
          )
        }
      end

    end
  end
end
