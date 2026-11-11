# frozen_string_literal: true

module Interfacets
  module Client
    module Channels
      class Url
        include(Channels::Base)

        type("interfacets:url")

        class Builder
          attr_reader(:state)
          def initialize
            @state = {}
          end

          def path(path, query: {})
            state[:urlSpec] = {
              url: (
                System
                  .current_bus
                  .url_for(path)
              ),
              queryParams: query,
            }
          end

          def redirect(url, query: {})
            state[:redirectUrlSpec] = { url:, query: }
          end

          def render(path, query: {})
            state[:renderUrlSpec] = {
              url: (
                System
                  .current_bus
                  .url_for(path)
              ),
              queryParams: query,
            }
          end
          alias_method(:navigate, :render)

          def clear_transient
            state.delete(:renderUrlSpec)
          end
        end

        def prepare(entity)
          @builder ||= Builder.new
        end

        def builder(stream = "default")
          @builder
        end

        def handle(event:, entity:, build_entity:)
          facet_name = event.fetch("facet")
          id = event.dig(
            "payload",
            "payload",
            "attributes",
            "internal_entity_id"
          )

          built_entity = build_entity.(facet_name, id)

          Shared::Entities::Bus
            .new(entity: built_entity)
            .handle(
              event: event.fetch("payload")
            )
        end

        def result
          {
            streams: {
              default: builder.state.dup,
            },
          }.tap { builder.clear_transient }
        end
      end
    end
  end
end
