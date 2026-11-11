# frozen_string_literal: true

module Interfacets
  module Client
    class System
      module Transmit
        def self.call(data)
          Kernel.js_eval(
            "self.rubyEvent(#{data.to_json})"
          )
        end
      end

      class << self
        attr_accessor(
          :current_bus,
        )
        attr_writer(:logger)

        def logger
          @logger ||= InterfacetsLogger.main
        end

        def start(transmit: Transmit)
          @instance = new(transmit)
        end
      end

      attr_accessor(:transmit)
      def initialize(transmit)
        @transmit = transmit
      end

      def handle(event)
        if event.fetch("type") == "interfacets:system:create_bus"
          create_bus(event.fetch("payload"))
        else
          bus_id = event.dig("destination", "bus")
          raise(
            "unknown event: #{event.inspect}"
          ) unless bus_id

          System.current_bus = bus_registry.fetch(bus_id)
          payload = System.current_bus.handle(event)

          transmit.(
            {
              type: "interfacets:system:render",
              payload:,
            },
          )
        end
      ensure
        GC.start
      end

      def create_bus(payload)
        id = payload.fetch("id")
        hydration_event = payload.fetch("hydration")

        channel_ids = payload.fetch("channel_ids")

        bus = Bus.new(
          id:,
          channels: [
            Channels::Api.new(id: "interfacets:api"),
            Channels::React::Channel.new(id: "dom"),
            Channels::Url.new(id: "url"),
            (Channels::Timer.new(id: "timer") if channel_ids.include?("timer")),
            (Channels::Audio.new(id: "audio") if channel_ids.include?("audio")),
            (Channels::Pubsub.new(id: "pubsub") if channel_ids.include?("pubsub")),
          ].compact,
          root_url: payload.fetch("config").fetch("root_url"),
        )
        bus_registry[id] = bus

        # The page load is a request too: the server minted the id of its reply.
        bus.channel("interfacets:api").expect_reply(
          hydration_event
            .fetch("payload")
            .fetch("payload")
            .fetch("in_reply_to")
        )

        handle(hydration_event)
      end

      def bus_registry
        @bus_registry ||= {}
      end
    end
  end
end
