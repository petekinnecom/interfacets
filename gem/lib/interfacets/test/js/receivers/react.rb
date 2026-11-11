# frozen_string_literal: true

require("nokogiri")
require_relative("./react/node")

module Interfacets
  module Test
    module Js
      module Receivers
        class React
          attr_reader(:node)
          attr_reader(
            :name,
            :validation_engine,
            :actions
          )
          def initialize(name:, validation_engine: nil)
            @name = name
            @validation_engine = validation_engine
            @actions = {}
          end

          def receive(payload:, dispatch:)
            @dispatch = dispatch
            @actions = nil
            @node&.stale!
            @node = Node.parse(
              json: payload,
              dispatch:,
              validation_engine:
            )
          end

          def handler
            @node
          end
        end
      end
    end
  end
end
