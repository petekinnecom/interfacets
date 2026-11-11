# frozen_string_literal: true

module Interfacets
  module Test
    module Js
      module Receivers
        class Pubsub
          attr_reader(:name, :topics)
          def initialize(name:)
            @name = name
            @topics = []
          end

          alias_method(:streams, :topics)
          alias_method(:listening, :topics)

          def receive(payload:, dispatch:)
            @dispatch = dispatch

            if payload.nil? || payload.empty? || payload.dig("streams", "default").nil?
              @topics = []
              return
            end

            listen = payload.dig("streams", "default", "listen")
            @topics = Array(listen).map(&:to_s)
          end

          def handler
            self
          end

          def listening?(topic)
            topics.include?(topic.to_s)
          end

          def notify(topic, data = {}) # rubocop:disable Naming/PredicateMethod
            return false unless listening?(topic)
            return false unless @dispatch

            @dispatch.call(
              { "topic" => topic.to_s, "data" => data }
            )
            true
          end
        end
      end
    end
  end
end
