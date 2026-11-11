# frozen_string_literal: true

module Interfacets
  module Client
    module Channels
      class Pubsub
        include(Channels::Base)

        type("interfacets:pubsub")

        class Builder
          attr_reader(:topics)
          def initialize
            @topics = []
          end

          def reset
            @topics = []
          end

          def listen(*names)
            names.flatten.each do |name|
              next if Shared::Utils.blank?(name)

              str = name.to_s
              @topics << str unless @topics.include?(str)
            end
          end
        end

        def prepare(_entity)
          @builder ||= Builder.new
          @builder.reset
        end

        def builder(_stream = "default")
          @builder ||= Builder.new
        end

        def result
          {
            streams: {
              default: {
                listen: builder.topics.dup,
              },
            },
          }
        end

        # The channel does not interpret messages: it hands them to the entity,
        # which decides what they mean (see Shared::Refreshable for a ready-made
        # handler).
        def handle(event:, entity:, **)
          unless entity.respond_to?(:on_pubsub)
            System.logger.debug(
              "pubsub message dropped: #{entity.class} does not define on_pubsub"
            )
            return
          end

          entity.on_pubsub(
            topic: event["topic"],
            data: event["data"]
          )
        end
      end
    end
  end
end
