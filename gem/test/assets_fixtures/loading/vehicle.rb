# frozen_string_literal: true

module Facets
  module WasmLab
    class Vehicle
      include(Timestamped)

      def self.inherited(subclass)
        HookLog.record(
          "inherited:#{name}>#{subclass.name}"
        )
        super
      end

      def wheels
        4
      end

      def describe
        "#{self
             .class
             .name
             .split('::')
             .last} with #{wheels} wheels"
      end
    end
  end
end
