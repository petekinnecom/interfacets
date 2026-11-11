# frozen_string_literal: true

module Interfacets
  module Test
    module Js
      module Receivers
        # Simulates the browser audio channel: records the events a facet asks for (play, load,
        # request-mic, start-record, stop-record) and lets a test answer them the way the browser
        # would.
        class Audio
          include(Enumerable)

          attr_reader(:name, :events)
          def initialize(name:)
            @name = name
            @events = []
          end

          def receive(payload:, dispatch:)
            @dispatch = dispatch

            event = payload&.dig("streams", "default")
            return if event.nil? || event.empty?

            events << event
          end

          def handler
            self
          end

          def each(&)
            events.each(&)
          end

          def first
            events.first
          end

          def last
            events.last
          end

          def clear
            @events = []
          end

          # Answers a request like the browser does, e.g. `audio.respond_to(audio.last, "loaded")`:
          # sends an event of `type` carrying the request's id (and any extra payload) back to the
          # facet.
          def respond_to(request, type, payload = {})
            @dispatch.call(
              { "type" => type,
                "payload" => { "id" => request.fetch("id") }.merge(payload) }
            )
          end
        end
      end
    end
  end
end
