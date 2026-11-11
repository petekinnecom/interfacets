# frozen_string_literal: true

module Facets
  module WasmLab
    # Collects the order in which Module/Class hooks fire. Rendered by the
    # loading facet so system tests can assert on what the mruby client did.
    module HookLog
      def self.events
        @events ||= []
      end

      def self.record(message)
        events << message
      end
    end
  end
end
